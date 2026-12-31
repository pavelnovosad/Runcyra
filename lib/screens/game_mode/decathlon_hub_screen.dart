import 'dart:ui' as ui;
import '../../widgets/cyra/modal_semantics_scope.dart';

import 'package:flutter/material.dart';
import '../../services/athletics/combined_events_scoring_service.dart';
import '../../services/haptic_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common/light_surface_accents.dart';
import '../../widgets/effects/effects.dart';
import '../../localization/app_strings.dart';
import '../../utils/numeric_form_validators.dart';
import '../../widgets/cyra/cyra_focusable_tap.dart';
import '../../widgets/cyra/cyra_selector_group.dart';

/// Interactive World Athletics Combined Events Scorecard & Simulator Screen.
class DecathlonHubScreen extends StatefulWidget {
  const DecathlonHubScreen({super.key});

  @override
  State<DecathlonHubScreen> createState() => _DecathlonHubScreenState();
}

class _DecathlonHubScreenState extends State<DecathlonHubScreen> {
  final _scoringService = CombinedEventsScoringService.instance;

  CombinedEventType _selectedType = CombinedEventType.decathlon;
  late Map<String, double> _currentMarks;
  int _targetPoints = 8000;

  // Historic Benchmark Presets
  static const Map<String, double> _sebrle9026 = {
    '100m': 10.64,
    'LJ': 8.11,
    'SP': 15.33,
    'HJ': 2.12,
    '400m': 47.79,
    '110H': 13.92,
    'DT': 47.92,
    'PV': 5.20,
    'JT': 70.16,
    '1500m': 261.95, // 4:21.95
  };

  static const Map<String, double> _eaton9039 = {
    '100m': 10.35,
    'LJ': 8.03,
    'SP': 14.66,
    'HJ': 2.05,
    '400m': 46.90,
    '110H': 13.56,
    'DT': 42.53,
    'PV': 5.20,
    'JT': 61.96,
    '1500m': 273.52, // 4:33.52
  };

  static const Map<String, double> _thiam7013 = {
    '100H': 13.34,
    'HJ': 1.98,
    'SP': 15.24,
    '200m': 24.40,
    'LJ': 6.58,
    'JT': 59.32,
    '800m': 135.27, // 2:15.27
  };

  @override
  void initState() {
    super.initState();
    _currentMarks = Map<String, double>.from(_sebrle9026);
  }

  void _switchEventType(CombinedEventType type) {
    if (_selectedType == type) return;
    HapticService.selection();
    setState(() {
      _selectedType = type;
      if (type == CombinedEventType.decathlon) {
        _currentMarks = Map<String, double>.from(_sebrle9026);
        _targetPoints = 8000;
      } else {
        _currentMarks = Map<String, double>.from(_thiam7013);
        _targetPoints = 6000;
      }
    });
  }

  void _loadPreset(String title, Map<String, double> presetMarks, int target) {
    HapticService.success();
    setState(() {
      _currentMarks = Map<String, double>.from(presetMarks);
      _targetPoints = target;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Loaded historic profile: {title}'.trWith({'title': title}),
        ),
        duration: const Duration(seconds: 5),
        showCloseIcon: true,
        backgroundColor: AppTheme.shellText,
      ),
    );
  }

  void _editDisciplineMark(CombinedDiscipline discipline, double currentMark) {
    HapticService.selection();
    final textController = TextEditingController(
      text: discipline.isTime && currentMark >= 60
          ? '${currentMark ~/ 60}:${(currentMark % 60).toStringAsFixed(2).padLeft(5, '0')}'
          : currentMark.toStringAsFixed(2),
    );
    final focusNode = FocusNode();

    double previewMark = currentMark;
    int previewPts = discipline.calculatePoints(previewMark);
    String? errorText;

    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (dialogContext, setDialogState) {
            void updatePreview(String val) {
              final parsed = NumericFormValidators.parseDecathlonMark(
                val,
                isTime: discipline.isTime,
              );
              if (parsed != null) {
                setDialogState(() {
                  errorText = null;
                  previewMark = parsed;
                  previewPts = discipline.calculatePoints(previewMark);
                });
              } else {
                setDialogState(() {
                  errorText = NumericFormValidators.decathlonMark(
                    val,
                    isTime: discipline.isTime,
                    unit: discipline.unit,
                    context: dialogContext,
                  );
                });
              }
            }

            final ptsDelta =
                previewPts - discipline.calculatePoints(currentMark);
            final deltaSign = ptsDelta >= 0 ? '+$ptsDelta' : '$ptsDelta';
            final deltaColor = ptsDelta >= 0
                ? const Color(0xFF2ECC71)
                : Colors.redAccent;

            return AlertDialog(
              scrollable: true,
              backgroundColor: AppTheme.shellSurface,
              surfaceTintColor: Colors.transparent,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: const BorderSide(color: AppTheme.shellBorder),
              ),
              title: Row(
                children: [
                  LightSurfaceAccentPill(
                    label: discipline.code,
                    accent: AppTheme.accessibleCyan,
                    surface: AppTheme.shellSurface,
                    tintAlpha: 0.12,
                    borderRadius: 6,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    textStyle: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                      fontFeatures: [ui.FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      discipline.nameEn.tr(),
                      style: const TextStyle(
                        color: AppTheme.shellText,
                        fontSize: 16,
                      ),
                    ),
                  ),
                ],
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Enter mark in ({unit}):'.trWith({'unit': discipline.unit}),
                    style: const TextStyle(
                      color: AppTheme.shellMuted,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: textController,
                    focusNode: focusNode,
                    autofocus: true,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    style: const TextStyle(
                      color: AppTheme.shellText,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      fontFeatures: [ui.FontFeature.tabularFigures()],
                    ),
                    decoration: InputDecoration(
                      labelText: discipline.isTime
                          ? 'e.g. 10.45 or 4:18.20'.tr()
                          : 'e.g. 7.85'.tr(),
                      hintText: discipline.isTime
                          ? 'e.g. 10.45 or 4:18.20'.tr()
                          : 'e.g. 7.85'.tr(),
                      errorText: errorText,
                      hintStyle: const TextStyle(
                        color: AppTheme.shellMuted,
                        fontSize: 14,
                      ),
                      filled: true,
                      fillColor: AppTheme.shellBackground,
                      suffixText: discipline.unit,
                      suffixStyle: TextStyle(
                        color: AppTheme.resolveLightStatusTone(
                          AppTheme.accessibleCyan,
                          surface: AppTheme.shellBackground,
                        ),
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: const BorderSide(
                          color: AppTheme.inputBorderColor,
                        ),
                      ),
                    ),
                    onChanged: updatePreview,
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppTheme.shellBackground,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppTheme.shellBorder),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Projected points:'.tr(),
                          style: const TextStyle(
                            color: AppTheme.shellMuted,
                            fontSize: 13,
                          ),
                        ),
                        Row(
                          children: [
                            Text(
                              '{pts} pts'.trWith({'pts': '$previewPts'}),
                              style: const TextStyle(
                                color: AppTheme.shellText,
                                fontWeight: FontWeight.bold,
                                fontSize: 15,
                                fontFeatures: [ui.FontFeature.tabularFigures()],
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              '($deltaSign)',
                              style: TextStyle(
                                color: deltaColor,
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                                fontFeatures: const [
                                  ui.FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () {
                    HapticService.selection();
                    Navigator.of(ctx).pop();
                  },
                  child: Text(
                    'Cancel'.tr(),
                    style: const TextStyle(color: AppTheme.shellMuted),
                  ),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.accessibleCyan,
                    foregroundColor: AppTheme.onSurfaceForBackground(
                      AppTheme.accessibleCyan,
                    ),
                    iconColor: AppTheme.onSurfaceForBackground(
                      AppTheme.accessibleCyan,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ).withDualContrastFocus(),
                  onPressed: () {
                    final err = NumericFormValidators.decathlonMark(
                      textController.text,
                      isTime: discipline.isTime,
                      unit: discipline.unit,
                      context: dialogContext,
                    );
                    if (err != null) {
                      setDialogState(() => errorText = err);
                      NumericFormValidators.reportError(
                        dialogContext,
                        err,
                        focusNode: focusNode,
                      );
                      return;
                    }
                    final validMark = NumericFormValidators.parseDecathlonMark(
                      textController.text,
                      isTime: discipline.isTime,
                    )!;
                    HapticService.medium();
                    setState(() {
                      _currentMarks[discipline.code] = validMark;
                    });
                    Navigator.of(ctx).pop();
                  },
                  child: Text(
                    'Save Result'.tr(),
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    const primaryCyan = AppTheme.accessibleCyan;
    const emeraldGreen = Color(0xFF059669);
    const amberGold = AppTheme.accessibleAmber;

    final report = _scoringService.evaluateScorecard(
      type: _selectedType,
      marksByCode: _currentMarks,
    );

    final finalReqMark = _scoringService.calculateFinalEventRequirement(
      type: _selectedType,
      marksByCode: _currentMarks,
      targetTotal: _targetPoints,
    );

    final disciplines = _scoringService.getDisciplines(_selectedType);
    final day1Entries = report.entries
        .where((e) => e.discipline.day == 1)
        .toList();
    final day2Entries = report.entries
        .where((e) => e.discipline.day == 2)
        .toList();
    final finalDiscipline = disciplines.isNotEmpty ? disciplines.last : null;

    return Scaffold(
      backgroundColor: AppTheme.shellBackground,
      appBar: AppBar(
        title: Semantics(
          header: true,
          headingLevel: 1,
          child: Text(
            _selectedType == CombinedEventType.decathlon
                ? 'CHAMPIONSHIP DECATHLON'.tr()
                : 'CHAMPIONSHIP HEPTATHLON'.tr(),
            style: const TextStyle(
              fontWeight: FontWeight.bold,
              letterSpacing: 1.1,
              fontSize: 16,
            ),
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.bookmark_added_outlined, color: primaryCyan),
            tooltip: 'Historic Presets'.tr(),
            onPressed: () {
              HapticService.selection();
              _showPresetsSheet(context);
            },
          ),
        ],
        backgroundColor: AppTheme.shellBackground,
        foregroundColor: AppTheme.shellText,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Event Type Selector Toggle
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: AppTheme.shellSurface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppTheme.shellBorder),
              ),
              child: CyraSelectorGroup.radio(
                semanticLabel: 'Combined event type'.tr(),
                child: Row(
                  children: [
                    Expanded(
                      child: CyraFocusableTap(
                        selected: _selectedType == CombinedEventType.decathlon,
                        onTap: () =>
                            _switchEventType(CombinedEventType.decathlon),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          decoration: BoxDecoration(
                            color: _selectedType == CombinedEventType.decathlon
                                ? primaryCyan.withValues(alpha: 0.12)
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color:
                                  _selectedType == CombinedEventType.decathlon
                                  ? primaryCyan
                                  : Colors.transparent,
                            ),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            'Decathlon (Men · 10 events)'.tr(),
                            style: TextStyle(
                              color:
                                  _selectedType == CombinedEventType.decathlon
                                  ? primaryCyan
                                  : AppTheme.shellMuted,
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: CyraFocusableTap(
                        selected: _selectedType == CombinedEventType.heptathlon,
                        onTap: () =>
                            _switchEventType(CombinedEventType.heptathlon),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          decoration: BoxDecoration(
                            color: _selectedType == CombinedEventType.heptathlon
                                ? amberGold.withValues(alpha: 0.12)
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color:
                                  _selectedType == CombinedEventType.heptathlon
                                  ? amberGold
                                  : Colors.transparent,
                            ),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            'Heptathlon (Women · 7 events)'.tr(),
                            style: TextStyle(
                              color:
                                  _selectedType == CombinedEventType.heptathlon
                                  ? amberGold
                                  : AppTheme.shellMuted,
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Score Summary Hero Card
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20.0),
              decoration: BoxDecoration(
                color: AppTheme.shellSurface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: primaryCyan.withValues(alpha: 0.35)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.04),
                    blurRadius: 14,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                children: [
                  Text(
                    'TOTAL SCORE (WORLD ATHLETICS)'.tr(),
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppTheme.shellMuted,
                      letterSpacing: 1.1,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${report.totalPoints} PTS',
                    style: const TextStyle(
                      fontSize: 34,
                      fontWeight: FontWeight.bold,
                      color: emeraldGreen,
                      fontFeatures: [ui.FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(height: 4),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: emeraldGreen.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: emeraldGreen.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Text(
                      report.masterTier.toUpperCase(),
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: emeraldGreen,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Divider(color: AppTheme.hairline),
                  const SizedBox(height: 10),

                  // Day 1 vs Day 2 Split Summary
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _buildDaySplitItem(
                        'DAY 1'.tr(),
                        '{pts} pts'.trWith({'pts': '${report.day1Points}'}),
                        primaryCyan,
                        report.totalPoints > 0
                            ? report.day1Points / report.totalPoints
                            : 0.5,
                      ),
                      Container(width: 1, height: 36, color: AppTheme.hairline),
                      _buildDaySplitItem(
                        'DAY 2'.tr(),
                        '{pts} pts'.trWith({'pts': '${report.day2Points}'}),
                        amberGold,
                        report.totalPoints > 0
                            ? report.day2Points / report.totalPoints
                            : 0.5,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Reverse Target Projection Card
            if (finalDiscipline != null)
              _buildTargetProjectionCard(
                finalDiscipline: finalDiscipline,
                finalReqMark: finalReqMark,
                report: report,
                primaryCyan: primaryCyan,
              ),
            const SizedBox(height: 16),

            // Discipline Balance Diagnostics Card
            _buildBalanceDiagnosisCard(report),
            const SizedBox(height: 16),

            // 3D Jump Dynamics & Flight Trajectory Banner
            CyraFocusableTap(
              useMaterialInk: true,
              expand: true,
              onTap: () {
                HapticService.selection();
                final hjEntry = [...day1Entries, ...day2Entries].firstWhere(
                  (e) => e.discipline.code == 'HJ',
                  orElse: () => day1Entries.first,
                );
                _showJumpTrajectoryModal(hjEntry);
              },
              borderRadius: BorderRadius.circular(12),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: AppTheme.shellSurface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: primaryCyan.withValues(alpha: 0.3)),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: primaryCyan.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(
                        Icons.view_in_ar,
                        color: primaryCyan,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '3D JUMP KINEMATICS & BALLISTICS'.tr(),
                            style: const TextStyle(
                              color: AppTheme.shellText,
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                              letterSpacing: 0.5,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Simulate center of mass, crossbar clearance, mat impact, and kinetic energy'
                                .tr(),
                            style: const TextStyle(
                              color: AppTheme.shellMuted,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Icon(
                      Icons.arrow_forward_ios,
                      color: primaryCyan,
                      size: 14,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),

            // Day 1 Events
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    'DAY 1: PERFORMANCES & POINTS'.tr(),
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.shellText,
                      letterSpacing: 0.5,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  'Subtotal: {pts} pts'.trWith({'pts': '${report.day1Points}'}),
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: primaryCyan,
                    fontFeatures: [ui.FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ...day1Entries.map(
              (e) => _buildInteractiveEventTile(e, primaryCyan),
            ),
            const SizedBox(height: 20),

            // Day 2 Events
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    'DAY 2: PERFORMANCES & POINTS'.tr(),
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.shellText,
                      letterSpacing: 0.5,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  'Subtotal: {pts} pts'.trWith({'pts': '${report.day2Points}'}),
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: amberGold,
                    fontFeatures: [ui.FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ...day2Entries.map((e) => _buildInteractiveEventTile(e, amberGold)),
            const SizedBox(height: 30),
          ],
        ),
      ),
    );
  }

  Widget _buildDaySplitItem(
    String label,
    String points,
    Color color,
    double ratio,
  ) {
    return Column(
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 11,
            color: AppTheme.shellMuted,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          points,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: color,
            fontFeatures: const [ui.FontFeature.tabularFigures()],
          ),
        ),
        const SizedBox(height: 2),
        Text(
          '{pct}% of total'.trWith({'pct': (ratio * 100).toStringAsFixed(1)}),
          style: const TextStyle(
            fontSize: 10,
            color: AppTheme.shellMuted,
            fontFeatures: [ui.FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }

  Widget _buildTargetProjectionCard({
    required CombinedDiscipline finalDiscipline,
    required double? finalReqMark,
    required CombinedEventsReport report,
    required Color primaryCyan,
  }) {
    String message;
    Color statusColor;

    if (finalReqMark == null) {
      message = 'Target of {target} pts is already surpassed by current marks!'
          .trWith({'target': '$_targetPoints'});
      statusColor = const Color(0xFF059669);
    } else if (finalReqMark <= 0.0) {
      message = 'Target of {target} pts is reached ahead of schedule!'.trWith({
        'target': '$_targetPoints',
      });
      statusColor = const Color(0xFF059669);
    } else {
      final formattedTime = finalDiscipline.formatMark(finalReqMark);
      message =
          'To surpass {target} pts, you need {mark} or faster in the final {event}.'
              .trWith({
                'target': '$_targetPoints',
                'mark': formattedTime,
                'event': finalDiscipline.nameEn.tr(),
              });
      statusColor = primaryCyan;
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.shellSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: statusColor.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Row(
                  children: [
                    Icon(
                      Icons.flag_circle_outlined,
                      color: statusColor,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'TARGET POINT PROJECTION'.tr(),
                        style: const TextStyle(
                          color: AppTheme.shellText,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.8,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Semantics(
                label: 'TARGET POINT PROJECTION'.tr(),
                child: DropdownButton<int>(
                  value: _targetPoints,
                  dropdownColor: AppTheme.shellSurface,
                  style: TextStyle(
                    color: statusColor,
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                    fontFeatures: const [ui.FontFeature.tabularFigures()],
                  ),
                  underline: const SizedBox.shrink(),
                  items:
                      (_selectedType == CombinedEventType.decathlon
                              ? [7000, 7500, 8000, 8500, 9000]
                              : [5000, 5500, 6000, 6500, 7000])
                          .map(
                            (pts) => DropdownMenuItem(
                              value: pts,
                              child: Text(
                                '{pts} pts'.trWith({'pts': '$pts'}),
                                style: const TextStyle(
                                  fontFeatures: [
                                    ui.FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ),
                          )
                          .toList(),
                  onChanged: (val) {
                    if (val != null) {
                      HapticService.selection();
                      setState(() => _targetPoints = val);
                    }
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            message,
            style: const TextStyle(
              color: AppTheme.shellMuted,
              fontSize: 13,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBalanceDiagnosisCard(CombinedEventsReport report) {
    final track = report.categoryPoints['track'] ?? 0;
    final jump = report.categoryPoints['jump'] ?? 0;
    final thr = report.categoryPoints['throw'] ?? 0;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.shellSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.shellBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.analytics_outlined,
                color: AppTheme.accessibleCyan,
                size: 18,
              ),
              const SizedBox(width: 8),
              Text(
                'COMBINED EVENTS BALANCE DIAGNOSTICS'.tr(),
                style: const TextStyle(
                  color: AppTheme.shellText,
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                  letterSpacing: 0.6,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _buildCategoryPill(
                'Track & Hurdles'.tr(),
                '{pts} pts'.trWith({'pts': '$track'}),
                AppTheme.accessibleCyan,
              ),
              const SizedBox(width: 8),
              _buildCategoryPill(
                'Jumps'.tr(),
                '{pts} pts'.trWith({'pts': '$jump'}),
                const Color(0xFF7C3AED),
              ),
              const SizedBox(width: 8),
              _buildCategoryPill(
                'Throws'.tr(),
                '{pts} pts'.trWith({'pts': '$thr'}),
                const Color(0xFFC2410C),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            report.balanceDiagnosisCs,
            style: const TextStyle(
              color: AppTheme.shellMuted,
              fontSize: 12,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryPill(String label, String points, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: color.withValues(alpha: 0.25)),
        ),
        child: Column(
          children: [
            Text(
              label,
              style: const TextStyle(fontSize: 10, color: AppTheme.shellMuted),
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 2),
            Text(
              points,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.bold,
                color: color,
                fontFeatures: const [ui.FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInteractiveEventTile(
    CombinedEventScoreEntry entry,
    Color accent,
  ) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: AppTheme.shellSurface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppTheme.shellBorder),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: CyraFocusableTap(
              useMaterialInk: true,
              expand: true,
              onTap: () => _editDisciplineMark(entry.discipline, entry.mark),
              borderRadius: BorderRadius.circular(8),
              child: Row(
                children: [
                  Container(
                    constraints: const BoxConstraints(
                      minWidth: 44,
                      minHeight: 32,
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 4,
                    ),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      entry.discipline.code,
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: accent,
                        fontSize: 12,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          entry.discipline.nameEn.tr(),
                          style: const TextStyle(
                            color: AppTheme.shellText,
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          'Mark: {mark}'.trWith({'mark': entry.formattedMark}),
                          style: const TextStyle(
                            color: AppTheme.shellMuted,
                            fontSize: 12,
                            fontFeatures: [ui.FontFeature.tabularFigures()],
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
          Row(
            children: [
              if (entry.discipline.code == 'HJ' ||
                  entry.discipline.code == 'PV' ||
                  entry.discipline.code == 'LJ' ||
                  entry.discipline.code == '110H' ||
                  entry.discipline.code == '100H' ||
                  entry.discipline.code == 'JT' ||
                  entry.discipline.code == 'DT' ||
                  entry.discipline.code == '100m' ||
                  entry.discipline.code == '400m') ...[
                IconButton(
                  icon: const Icon(
                    Icons.view_in_ar,
                    size: 18,
                    color: AppTheme.accessibleCyan,
                  ),
                  tooltip: '3D Event Biomechanics'.tr(),
                  constraints: const BoxConstraints(
                    minWidth: 32,
                    minHeight: 32,
                  ),
                  padding: EdgeInsets.zero,
                  onPressed: () {
                    HapticService.selection();
                    _showDiscipline3DModal(entry);
                  },
                ),
                const SizedBox(width: 4),
              ],
              Text(
                '{pts} pts'.trWith({'pts': '${entry.points}'}),
                style: TextStyle(
                  color: AppTheme.resolveLightStatusTone(
                    const Color(0xFF059669),
                    surface: AppTheme.shellSurface,
                  ),
                  fontWeight: FontWeight.bold,
                  fontSize: 15,
                  fontFeatures: const [ui.FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(width: 10),
              const Icon(
                Icons.edit_outlined,
                size: 16,
                color: AppTheme.shellMuted,
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _showJumpTrajectoryModal(CombinedEventScoreEntry entry) {
    _showDiscipline3DModal(entry);
  }

  void _showDiscipline3DModal(CombinedEventScoreEntry entry) {
    final code = entry.discipline.code;
    Widget visualizerWidget;

    if (code == 'PV') {
      visualizerWidget = const Spatial3DPoleVaultMechanics(height: 440);
    } else if (code == '110H') {
      visualizerWidget = const Spatial3DHurdleKinematics(
        height: 440,
        initialDiscipline: HurdleDiscipline.men110H,
      );
    } else if (code == '100H') {
      visualizerWidget = const Spatial3DHurdleKinematics(
        height: 440,
        initialDiscipline: HurdleDiscipline.women100H,
      );
    } else if (code == 'JT') {
      visualizerWidget = const Spatial3DJavelinAero(height: 440);
    } else if (code == 'DT') {
      visualizerWidget = const Spatial3DDiscusThrowVortex(height: 440);
    } else if (code == '100m' || code == '400m') {
      visualizerWidget = const Spatial3DStartBlockRig(height: 440);
    } else {
      JumpDiscipline jumpDiscipline;
      double barHeight = entry.mark;
      if (code == 'HJ') {
        jumpDiscipline = JumpDiscipline.highJump;
      } else {
        jumpDiscipline = JumpDiscipline.longJump;
        barHeight = 0.0;
      }
      visualizerWidget = Spatial3DJumpTrajectory(
        height: 440,
        initialDiscipline: jumpDiscipline,
        barHeightMeters: barHeight,
      );
    }

    showCyraModalBottomSheet(
      context: context,
      semanticLabel: '3D ballistic trajectory'.tr(context),
      isScrollControlled: true,
      backgroundColor: AppTheme.shellSurface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppTheme.hairline,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          Icons.view_in_ar,
                          color: AppTheme.accessibleCyan,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Semantics(
                            header: true,
                            headingLevel: 3,
                            child: Text(
                              '3D BALLISTIC TRAJECTORY: {event}'.trWith({
                                'event': entry.discipline.code,
                              }),
                              style: const TextStyle(
                                color: AppTheme.shellText,
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 0.8,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    tooltip: 'Close'.tr(ctx),
                    icon: const Icon(
                      Icons.close,
                      color: AppTheme.shellMuted,
                      size: 20,
                    ),
                    onPressed: () {
                      HapticService.selection();
                      Navigator.of(ctx).pop();
                    },
                  ),
                ],
              ),
              const SizedBox(height: 8),
              visualizerWidget,
            ],
          ),
        ),
      ),
    );
  }

  void _showPresetsSheet(BuildContext context) {
    showCyraModalBottomSheet(
      context: context,
      semanticLabel: 'Historic Profiles & Combined Benchmarks'.tr(context),
      isScrollControlled: true,
      backgroundColor: AppTheme.shellSurface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  header: true,
                  headingLevel: 2,
                  child: Text(
                    'Historic Profiles & Combined Benchmarks'.tr(),
                    style: const TextStyle(
                      color: AppTheme.shellText,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                ListTile(
                  leading: const Icon(
                    Icons.emoji_events,
                    color: AppTheme.accessibleAmber,
                  ),
                  title: const Text(
                    'Roman Šebrle (Götzis 2001)',
                    style: TextStyle(color: AppTheme.shellText),
                  ),
                  subtitle: Text(
                    '9,026 pts (First human in history over 9,000 pts)'.tr(),
                    style: const TextStyle(
                      color: AppTheme.shellMuted,
                      fontSize: 12,
                      fontFeatures: [ui.FontFeature.tabularFigures()],
                    ),
                  ),
                  onTap: () {
                    HapticService.selection();
                    Navigator.of(ctx).pop();
                    _switchEventType(CombinedEventType.decathlon);
                    _loadPreset('Roman Šebrle 2001', _sebrle9026, 9000);
                  },
                ),
                ListTile(
                  leading: const Icon(
                    Icons.flash_on,
                    color: AppTheme.accessibleCyan,
                  ),
                  title: const Text(
                    'Ashton Eaton (London 2012 / Eugene)',
                    style: TextStyle(color: AppTheme.shellText),
                  ),
                  subtitle: Text(
                    '9,039 pts (Olympic record and sprint dominance)'.tr(),
                    style: const TextStyle(
                      color: AppTheme.shellMuted,
                      fontSize: 12,
                      fontFeatures: [ui.FontFeature.tabularFigures()],
                    ),
                  ),
                  onTap: () {
                    HapticService.selection();
                    Navigator.of(ctx).pop();
                    _switchEventType(CombinedEventType.decathlon);
                    _loadPreset('Ashton Eaton 2012', _eaton9039, 9000);
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.star, color: Color(0xFF059669)),
                  title: const Text(
                    'Nafissatou Thiam (Götzis 2017)',
                    style: TextStyle(color: AppTheme.shellText),
                  ),
                  subtitle: Text(
                    '7,013 pts (Peak women\'s heptathlon)'.tr(),
                    style: const TextStyle(
                      color: AppTheme.shellMuted,
                      fontSize: 12,
                      fontFeatures: [ui.FontFeature.tabularFigures()],
                    ),
                  ),
                  onTap: () {
                    HapticService.selection();
                    Navigator.of(ctx).pop();
                    _switchEventType(CombinedEventType.heptathlon);
                    _loadPreset('Nafissatou Thiam 2017', _thiam7013, 7000);
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
