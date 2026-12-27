import 'dart:ui' as ui;
import '../../widgets/cyra/modal_semantics_scope.dart';

import 'package:flutter/material.dart' hide Split;
import 'package:intl/intl.dart';

import '../../localization/app_strings.dart';
import '../../models/training_session.dart';
import '../../services/haptic_service.dart';
import '../../services/preferences/unit_preferences_service.dart';
import '../../services/training/workout_comparison_service.dart';
import '../../utils/formatters.dart';
import '../../widgets/cyra/cyra_focusable_tap.dart';

class WorkoutComparisonScreen extends StatefulWidget {
  const WorkoutComparisonScreen({
    super.key,
    required this.sessionA,
    required this.initialSessionB,
    this.candidates = const <TrainingSession>[],
  });

  final TrainingSession sessionA;
  final TrainingSession initialSessionB;
  final List<TrainingSession> candidates;

  @override
  State<WorkoutComparisonScreen> createState() =>
      _WorkoutComparisonScreenState();
}

class _WorkoutComparisonScreenState extends State<WorkoutComparisonScreen> {
  static const Color _bgGrouped = Color(0xFFF2F2F7);
  static const Color _cardSurface = Colors.white;
  static const Color _inkPrimary = Color(0xFF1C1C1E);
  static const Color _inkSecondary = Color(0xFF6C6C70);
  static const Color _inkTertiary = Color(0xFF8E8E93);
  static const Color _accentBlue = Color(0xFF007AFF);
  static const Color _trackOrange = Color(0xFFFF5E3A);
  static const Color _accentGreen = Color(0xFF248A3D);
  static const Color _accentAmber = Color(0xFFD97706);

  late TrainingSession _sessionA;
  late TrainingSession _sessionB;

  @override
  void initState() {
    super.initState();
    _sessionA = widget.sessionA;
    _sessionB = widget.initialSessionB;
    UnitPreferencesService.instance.isImperialNotifier.addListener(
      _onUnitPreferenceChanged,
    );
  }

  void _onUnitPreferenceChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    UnitPreferencesService.instance.isImperialNotifier.removeListener(
      _onUnitPreferenceChanged,
    );
    super.dispose();
  }

  void _swapSessions() {
    HapticService.selection();
    setState(() {
      final tmp = _sessionA;
      _sessionA = _sessionB;
      _sessionB = tmp;
    });
  }

  Future<void> _pickComparisonCandidate() async {
    final pool = widget.candidates
        .where((s) => s.id != _sessionA.id)
        .toList(growable: false);
    if (pool.isEmpty) return;

    HapticService.selection();
    final chosen = await showCyraModalBottomSheet<TrainingSession>(
      context: context,
      semanticLabel: 'Select workout B to compare'.tr(context),
      isScrollControlled: true,
      backgroundColor: _cardSurface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(ctx).height * 0.65,
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(
                    header: true,
                    headingLevel: 2,
                    child: Text(
                      'Select workout B to compare'.tr(context),
                      style: const TextStyle(
                        color: _inkPrimary,
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Flexible(
                    child: SizedBox(
                      height: (pool.length * 80.0).clamp(
                        0.0,
                        MediaQuery.sizeOf(ctx).height * 0.5,
                      ),
                      child: ListView.separated(
                        itemCount: pool.length,
                        separatorBuilder: (_, _) => Divider(
                          color: Colors.black.withValues(alpha: 0.08),
                          height: 10,
                        ),
                        itemBuilder: (_, idx) {
                          final item = pool[idx];
                          final selected = item.id == _sessionB.id;
                          final pace =
                              WorkoutComparisonService.effectivePaceSecondsPerKm(
                                item,
                              );
                          return ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(
                              item.displayTitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: _inkPrimary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            subtitle: Text(
                              '${DateFormat('d. M. yyyy').format(item.dateTime)} • ${RunCyraFormatters.formatDistanceKm(item.distance, decimals: 2)}'
                              '${pace != null ? ' • ${RunCyraFormatters.formatPaceSeconds(pace, includeUnit: true)}' : ''}',
                              style: const TextStyle(
                                color: _inkSecondary,
                                fontSize: 12,
                                fontFeatures: [ui.FontFeature.tabularFigures()],
                              ),
                            ),
                            trailing: selected
                                ? const Icon(
                                    Icons.check_circle_rounded,
                                    color: _accentBlue,
                                  )
                                : null,
                            onTap: () => Navigator.of(ctx).pop(item),
                          );
                        },
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );

    if (chosen != null && mounted) {
      setState(() => _sessionB = chosen);
    }
  }

  static String _formatPace(double? secondsPerKm) {
    return RunCyraFormatters.formatPaceSeconds(
      secondsPerKm,
      respectUnitPreference: false,
    );
  }

  static String _formatSignedDeltaSeconds(
    double? deltaSec, {
    String unit = ' s',
  }) {
    if (deltaSec == null || !deltaSec.isFinite) return '—';
    final rounded = deltaSec.round();
    if (rounded == 0) return '0$unit';
    final sign = rounded > 0 ? '+' : '';
    return '$sign$rounded$unit';
  }

  static String _formatSignedDurationDelta(Duration d) {
    final total = d.inSeconds;
    if (total == 0) return '0 s';
    final sign = total > 0 ? '+' : '-';
    final absSec = total.abs();
    final mins = absSec ~/ 60;
    final secs = absSec % 60;
    if (mins > 0) return '$sign$mins:${secs.toString().padLeft(2, '0')}';
    return '$sign$absSec s';
  }

  @override
  Widget build(BuildContext context) {
    final report = WorkoutComparisonService.compare(_sessionA, _sessionB);
    final paceBetter =
        report.avgPaceDeltaSec != null && report.avgPaceDeltaSec! <= 0;
    final hrBetter = report.avgHrDelta != null && report.avgHrDelta! <= 0;
    final efBetter =
        report.efficiencyDeltaPct != null && report.efficiencyDeltaPct! >= 0;

    return Scaffold(
      backgroundColor: _bgGrouped,
      appBar: AppBar(
        backgroundColor: _bgGrouped,
        foregroundColor: _inkPrimary,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          tooltip: 'Back'.tr(context),
          icon: const Icon(
            Icons.arrow_back_ios_new_rounded,
            color: _inkPrimary,
          ),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Semantics(
          header: true,
          headingLevel: 1,
          child: Text(
            'Workout comparison'.tr(context),
            style: const TextStyle(
              color: _inkPrimary,
              fontSize: 17,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Swap A ↔ B'.tr(context),
            icon: const Icon(Icons.swap_horiz_rounded, color: _accentBlue),
            onPressed: _swapSessions,
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          Row(
            children: [
              Expanded(
                child: _buildSessionHeaderCard(
                  tag: 'A',
                  accent: _trackOrange,
                  session: _sessionA,
                  paceSec: report.avgPaceASec,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: CyraFocusableTap(
                  onTap: widget.candidates.length > 1
                      ? _pickComparisonCandidate
                      : null,
                  borderRadius: BorderRadius.circular(16),
                  child: _buildSessionHeaderCard(
                    tag: 'B',
                    accent: _accentBlue,
                    session: _sessionB,
                    paceSec: report.avgPaceBSec,
                    showChangeHint: widget.candidates.length > 1,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            decoration: BoxDecoration(
              color: _cardSurface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: _accentBlue.withValues(alpha: 0.28),
                width: 0.8,
              ),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.insights_rounded,
                  size: 18,
                  color: _accentBlue,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    report.headlineSummary,
                    style: const TextStyle(
                      color: _inkPrimary,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _buildDeltaTile(
                  label: 'DELTA TEMPA',
                  primary: _formatSignedDeltaSeconds(
                    report.avgPaceDeltaSec == null
                        ? null
                        : (UnitPreferencesService.instance.isImperial
                              ? report.avgPaceDeltaSec! /
                                    UnitPreferencesService.kmToMiles
                              : report.avgPaceDeltaSec!),
                    unit: UnitPreferencesService.instance.isImperial
                        ? ' s/mi'
                        : ' s/km',
                  ),
                  subtitle:
                      '${RunCyraFormatters.formatPaceSeconds(report.avgPaceASec)} vs ${RunCyraFormatters.formatPaceSeconds(report.avgPaceBSec, includeUnit: true)}',
                  accent: report.avgPaceDeltaSec == null
                      ? _inkTertiary
                      : (paceBetter ? _accentGreen : _accentAmber),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildDeltaTile(
                  label: 'DISTANCE & TIME'.tr(context),
                  primary: () {
                    final isImp = UnitPreferencesService.instance.isImperial;
                    final d = isImp
                        ? report.distanceDeltaKm *
                              UnitPreferencesService.kmToMiles
                        : report.distanceDeltaKm;
                    return '${d >= 0 ? '+' : ''}${d.toStringAsFixed(2)} ${isImp ? 'mi' : 'km'}';
                  }(),
                  subtitle: '{label} {delta}'.trWith({
                    'label': 'Time'.tr(context),
                    'delta': _formatSignedDurationDelta(report.durationDelta),
                  }, context),
                  accent: _accentBlue,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _buildDeltaTile(
                  label: 'AVERAGE HR'.tr(context),
                  primary: _formatSignedDeltaSeconds(
                    report.avgHrDelta,
                    unit: ' bpm',
                  ),
                  subtitle: report.avgHrA != null && report.avgHrB != null
                      ? '${report.avgHrA!.round()} vs ${report.avgHrB!.round()} bpm'
                      : 'Incomplete HR data'.tr(context),
                  accent: report.avgHrDelta == null
                      ? _inkTertiary
                      : (hrBetter ? _accentGreen : _accentAmber),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildDeltaTile(
                  label: 'EFFICIENCY (EF)'.tr(context),
                  primary: report.efficiencyDeltaPct != null
                      ? '${report.efficiencyDeltaPct! >= 0 ? '+' : ''}${report.efficiencyDeltaPct!.toStringAsFixed(1)} %'
                      : '—',
                  subtitle:
                      report.efficiencyFactorA != null &&
                          report.efficiencyFactorB != null
                      ? '${report.efficiencyFactorA!.toStringAsFixed(2)} vs ${report.efficiencyFactorB!.toStringAsFixed(2)}'
                      : 'Requires HR on both runs'.tr(context),
                  accent: report.efficiencyDeltaPct == null
                      ? _inkTertiary
                      : (efBetter ? _accentGreen : _accentAmber),
                ),
              ),
            ],
          ),
          if (report.splitRows.isNotEmpty) ...[
            const SizedBox(height: 16),
            Container(
              decoration: BoxDecoration(
                color: _cardSurface,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: Colors.black.withValues(alpha: 0.06),
                  width: 0.8,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.04),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'SPLITS PER KILOMETER'.tr(context),
                    style: const TextStyle(
                      color: _inkSecondary,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.6,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      const SizedBox(
                        width: 42,
                        child: Text(
                          'KM',
                          style: TextStyle(
                            color: _inkSecondary,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          'WORKOUT A'.tr(context),
                          style: const TextStyle(
                            color: _trackOrange,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          'WORKOUT B'.tr(context),
                          style: const TextStyle(
                            color: _accentBlue,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(
                        width: 64,
                        child: Text(
                          'DELTA',
                          textAlign: TextAlign.right,
                          style: TextStyle(
                            color: _inkSecondary,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  for (final row in report.splitRows)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 42,
                            child: Text(
                              '${row.kilometer}',
                              style: const TextStyle(
                                color: _inkSecondary,
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                fontFeatures: [ui.FontFeature.tabularFigures()],
                              ),
                            ),
                          ),
                          Expanded(
                            child: Text(
                              _formatPace(row.paceASec),
                              style: const TextStyle(
                                color: _inkPrimary,
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                fontFeatures: [ui.FontFeature.tabularFigures()],
                              ),
                            ),
                          ),
                          Expanded(
                            child: Text(
                              _formatPace(row.paceBSec),
                              style: const TextStyle(
                                color: _inkSecondary,
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                fontFeatures: [ui.FontFeature.tabularFigures()],
                              ),
                            ),
                          ),
                          SizedBox(
                            width: 64,
                            child: Text(
                              _formatSignedDeltaSeconds(
                                row.paceDeltaSec,
                                unit: ' s',
                              ),
                              textAlign: TextAlign.right,
                              style: TextStyle(
                                color: row.paceDeltaSec == null
                                    ? _inkTertiary
                                    : (row.paceDeltaSec! <= 0
                                          ? _accentGreen
                                          : _accentAmber),
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                fontFeatures: const [
                                  ui.FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSessionHeaderCard({
    required String tag,
    required Color accent,
    required TrainingSession session,
    double? paceSec,
    bool showChangeHint = false,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _cardSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: accent.withValues(alpha: 0.36), width: 0.9),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  tag,
                  style: TextStyle(
                    color: accent,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  DateFormat('d. M. yy').format(session.dateTime),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: _inkSecondary,
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              if (showChangeHint)
                Icon(Icons.unfold_more_rounded, size: 15, color: accent),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            session.displayTitle,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: _inkPrimary,
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              height: 1.25,
            ),
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              '${RunCyraFormatters.formatDistanceKm(session.distance, decimals: 2)} • ${RunCyraFormatters.formatPaceSeconds(paceSec, includeUnit: true)}',
              style: TextStyle(
                color: accent,
                fontSize: 12,
                fontWeight: FontWeight.w700,
                fontFeatures: const [ui.FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDeltaTile({
    required String label,
    required String primary,
    required String subtitle,
    required Color accent,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _cardSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: Colors.black.withValues(alpha: 0.06),
          width: 0.8,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: _inkSecondary,
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              primary,
              maxLines: 1,
              style: TextStyle(
                color: accent,
                fontSize: 22,
                fontWeight: FontWeight.w800,
                fontFeatures: const [ui.FontFeature.tabularFigures()],
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: _inkSecondary,
              fontSize: 11.5,
              fontFeatures: [ui.FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}
