import 'dart:ui' as ui;
import '../cyra/modal_semantics_scope.dart';
import 'package:flutter/material.dart';
import '../../theme/app_theme.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';

import '../../screens/training/activity_recording_screen.dart';
import '../../services/preferences/unit_preferences_service.dart';
import '../../utils/formatters.dart';
import '../common/accessible_stepper_scope.dart';
import '../cyra/cyra_focusable_tap.dart';
import '../../localization/app_strings.dart';
import '../cyra/cyra_route_title.dart';

enum SplitStrategy { even, negativeSplit, conservativeStart }

/// Tactile, zero-latency Target Pace & Split Calculator Modal.
/// Built strictly to the Figma UI3 & Apple HIG design codex.
class PaceAndSplitCalculatorModal extends StatefulWidget {
  final double initialDistanceKm;
  final Duration? initialTime;

  const PaceAndSplitCalculatorModal({
    super.key,
    this.initialDistanceKm = 10.0,
    this.initialTime,
  });

  static Future<void> show(
    BuildContext context, {
    double initialDistanceKm = 10.0,
    Duration? initialTime,
  }) {
    HapticFeedback.lightImpact();
    return showCyraModalBottomSheet<void>(
      context: context,
      semanticLabel: 'Pace and split calculator'.tr(context),
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => PaceAndSplitCalculatorModal(
        initialDistanceKm: initialDistanceKm,
        initialTime: initialTime,
      ),
    );
  }

  @override
  State<PaceAndSplitCalculatorModal> createState() =>
      _PaceAndSplitCalculatorModalState();
}

class _PaceAndSplitCalculatorModalState
    extends State<PaceAndSplitCalculatorModal> {
  static const Color _bgCard = Color(0xFF141416);
  static const Color _borderSubtle = Color(0x14FFFFFF);
  static const Color _textSecondary = Color(0xFF8E8E93);
  static const Color _brandOrange = Color(0xFFFF5E3A);

  late double _distanceKm;
  late int _hours;
  late int _minutes;
  late int _seconds;

  SplitStrategy _strategy = SplitStrategy.negativeSplit;

  void _onUnitsChanged() {
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    UnitPreferencesService.instance.isImperialNotifier.addListener(
      _onUnitsChanged,
    );
    _distanceKm = widget.initialDistanceKm;
    final initialDuration = widget.initialTime ?? const Duration(minutes: 50);
    _hours = initialDuration.inHours;
    _minutes = initialDuration.inMinutes.remainder(60);
    _seconds = initialDuration.inSeconds.remainder(60);
  }

  @override
  void dispose() {
    UnitPreferencesService.instance.isImperialNotifier.removeListener(
      _onUnitsChanged,
    );
    super.dispose();
  }

  int get _totalSeconds => (_hours * 3600) + (_minutes * 60) + _seconds;

  double get _paceSecondsPerKm {
    if (_distanceKm <= 0 || _totalSeconds <= 0) return 300.0;
    return _totalSeconds / _distanceKm;
  }

  double get _speedKmh {
    if (_totalSeconds <= 0) return 0.0;
    return (_distanceKm / _totalSeconds) * 3600.0;
  }

  double get _paceSecondsPerMile => _paceSecondsPerKm * 1.60934;

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return Container(
      decoration: const BoxDecoration(
        color: _bgCard,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        border: Border(top: BorderSide(color: _borderSubtle, width: 0.8)),
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(20, 12, 20, bottomInset + 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Drag Handle
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.25),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 18),

              // Header
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Semantics(
                      header: true,
                      headingLevel: 2,
                      child: Text(
                        'Pace & Split Calculator'.tr(context),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.3,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    tooltip: 'Close',
                    icon: const Icon(
                      Icons.close_rounded,
                      color: _textSecondary,
                      size: 20,
                    ),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              Text(
                'Pick a goal to instantly get required pace and split times'.tr(
                  context,
                ),
                style: const TextStyle(color: _textSecondary, fontSize: 12),
              ),
              const SizedBox(height: 16),

              // Distance Preset Chips
              _buildDistanceSelector(),
              const SizedBox(height: 16),

              // Time Picker Steppers
              _buildTimePickerCard(),
              const SizedBox(height: 16),

              // Hero Pace Telemetry Result
              _buildPaceTelemetryCard(),
              const SizedBox(height: 16),

              // Split Strategy Segmented Control
              _buildStrategySelector(),
              const SizedBox(height: 14),

              // Splits Breakdown Table
              _buildSplitsTable(),
              const SizedBox(height: 20),

              // Action Dock
              _buildActionDock(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDistanceSelector() {
    final isImp = UnitPreferencesService.instance.isImperial;
    final presets = [
      {'label': isImp ? '3.1 mi' : '5 km', 'dist': 5.0},
      {'label': isImp ? '6.2 mi' : '10 km', 'dist': 10.0},
      {'label': 'Half Marathon'.tr(context), 'dist': 21.0975},
      {'label': 'Marathon'.tr(context), 'dist': 42.195},
    ];

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      child: Semantics(
        role: SemanticsRole.radioGroup,
        container: true,
        explicitChildNodes: true,
        child: Row(
          children: presets.map((p) {
            final dist = p['dist'] as double;
            final isSelected = (_distanceKm - dist).abs() < 0.05;
            return Padding(
              padding: const EdgeInsets.only(right: 8),
              child: CyraFocusableTap(
                selected: isSelected,
                inMutuallyExclusiveGroup: true,
                onTap: () {
                  HapticFeedback.selectionClick();
                  setState(() {
                    _distanceKm = dist;
                    // Set default realistic goal if changing distance
                    if (dist == 5.0) {
                      _hours = 0;
                      _minutes = 24;
                      _seconds = 30;
                    } else if (dist == 10.0) {
                      _hours = 0;
                      _minutes = 49;
                      _seconds = 59;
                    } else if (dist > 20 && dist < 30) {
                      _hours = 1;
                      _minutes = 45;
                      _seconds = 0;
                    } else if (dist > 40) {
                      _hours = 3;
                      _minutes = 45;
                      _seconds = 0;
                    }
                  });
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: isSelected ? _brandOrange : const Color(0xFF1C1C1E),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isSelected
                          ? _brandOrange
                          : Colors.white.withValues(alpha: 0.08),
                      width: 0.8,
                    ),
                  ),
                  child: Text(
                    p['label'] as String,
                    style: TextStyle(
                      color: isSelected ? Colors.white : _textSecondary,
                      fontSize: 12.5,
                      fontWeight: isSelected
                          ? FontWeight.w700
                          : FontWeight.w600,
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  Widget _buildTimePickerCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF1C1C1E),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _borderSubtle, width: 0.8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'TARGET TIME'.tr(context),
            style: const TextStyle(
              color: _textSecondary,
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.6,
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 4,
            runSpacing: 8,
            children: [
              _buildTimeUnitStepper(
                label: 'HRS'.tr(context),
                value: _hours,
                min: 0,
                max: 23,
                onChanged: (v) => setState(() => _hours = v.clamp(0, 23)),
              ),
              const Text(
                ':',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                ),
              ),
              _buildTimeUnitStepper(
                label: 'MIN',
                value: _minutes,
                min: 0,
                max: 59,
                onChanged: (v) => setState(() => _minutes = v.clamp(0, 59)),
              ),
              const Text(
                ':',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                ),
              ),
              _buildTimeUnitStepper(
                label: 'SEC',
                value: _seconds,
                min: 0,
                max: 59,
                onChanged: (v) => setState(() => _seconds = v.clamp(0, 59)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTimeUnitStepper({
    required String label,
    required int value,
    required int min,
    required int max,
    required ValueChanged<int> onChanged,
  }) {
    final canDecrease = value > min;
    final canIncrease = value < max;
    final formatted = value.toString().padLeft(2, '0');
    return AccessibleStepperScope(
      label: label,
      valueText: formatted,
      decreasedValueText: canDecrease
          ? (value - 1).toString().padLeft(2, '0')
          : null,
      increasedValueText: canIncrease
          ? (value + 1).toString().padLeft(2, '0')
          : null,
      onDecrease: canDecrease ? () => onChanged(value - 1) : null,
      onIncrease: canIncrease ? () => onChanged(value + 1) : null,
      child: Column(
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildStepperButton(
                icon: Icons.remove,
                semanticLabel: '${'Decrease'.tr(context)} $label',
                onPressed: canDecrease
                    ? () {
                        HapticFeedback.lightImpact();
                        onChanged(value - 1);
                      }
                    : null,
              ),
              const SizedBox(width: 8),
              Container(
                width: 48,
                alignment: Alignment.center,
                child: Text(
                  formatted,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 26,
                    fontWeight: FontWeight.w800,
                    fontFeatures: [ui.FontFeature.tabularFigures()],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              _buildStepperButton(
                icon: Icons.add,
                semanticLabel: '${'Increase'.tr(context)} $label',
                onPressed: canIncrease
                    ? () {
                        HapticFeedback.lightImpact();
                        onChanged(value + 1);
                      }
                    : null,
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: const TextStyle(
              color: _textSecondary,
              fontSize: 10,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStepperButton({
    required IconData icon,
    required String semanticLabel,
    required VoidCallback? onPressed,
  }) {
    final enabled = onPressed != null;
    return CyraFocusableTap(
      exposeDisabledSemantics: true,
      semanticLabel: semanticLabel,
      onTap: onPressed,
      child: Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: enabled ? 0.08 : 0.04),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Icon(
          icon,
          color: Colors.white.withValues(alpha: enabled ? 1.0 : 0.35),
          size: 16,
        ),
      ),
    );
  }

  String _formatPaceMmSs(double secondsPerUnit) =>
      RunCyraFormatters.formatPaceSeconds(
        secondsPerUnit,
        fallback: '0:00',
        respectUnitPreference: false,
      );

  Widget _buildPaceTelemetryCard() {
    final units = UnitPreferencesService.instance;
    final isImp = units.isImperial;
    final kmPaceStr = _formatPaceMmSs(_paceSecondsPerKm);
    final milePaceStr = _formatPaceMmSs(_paceSecondsPerMile);
    final primaryPaceStr = isImp ? milePaceStr : kmPaceStr;
    final primaryPaceUnit = isImp ? '/mi' : '/km';
    final secondaryPaceText = isImp ? '$kmPaceStr /km' : '$milePaceStr /mi';
    final speedDisplay = units
        .speedInPreferredUnit(_speedKmh)
        .toStringAsFixed(1);

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _brandOrange.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: _brandOrange.withValues(alpha: 0.35),
          width: 0.8,
        ),
      ),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.end,
        spacing: 12,
        runSpacing: 8,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'REQUIRED AVERAGE PACE'.tr(context),
                style: const TextStyle(
                  color: _brandOrange,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.5,
                ),
              ),
              const SizedBox(height: 4),
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.end,
                spacing: 4,
                runSpacing: 2,
                children: [
                  Text(
                    primaryPaceStr,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 34,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -1.0,
                      fontFeatures: [ui.FontFeature.tabularFigures()],
                    ),
                  ),
                  Text(
                    primaryPaceUnit,
                    style: const TextStyle(
                      color: _brandOrange,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ],
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '$speedDisplay ${units.speedUnit}',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  fontFeatures: [ui.FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(height: 3),
              Text(
                secondaryPaceText,
                style: const TextStyle(
                  color: _textSecondary,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  fontFeatures: [ui.FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStrategySelector() {
    return Semantics(
      role: SemanticsRole.radioGroup,
      container: true,
      explicitChildNodes: true,
      child: Row(
        children: [
          _buildStrategyChip(
            title: 'Even splits'.tr(context),
            strategy: SplitStrategy.even,
          ),
          const SizedBox(width: 6),
          _buildStrategyChip(
            title: 'Negative (-1.5%)'.tr(context),
            strategy: SplitStrategy.negativeSplit,
          ),
          const SizedBox(width: 6),
          _buildStrategyChip(
            title: 'Conservative'.tr(context),
            strategy: SplitStrategy.conservativeStart,
          ),
        ],
      ),
    );
  }

  Widget _buildStrategyChip({
    required String title,
    required SplitStrategy strategy,
  }) {
    final isSelected = _strategy == strategy;
    return Expanded(
      child: CyraFocusableTap(
        selected: isSelected,
        inMutuallyExclusiveGroup: true,
        onTap: () {
          HapticFeedback.selectionClick();
          setState(() => _strategy = strategy);
        },
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: isSelected
                ? Colors.white.withValues(alpha: 0.12)
                : const Color(0xFF1C1C1E),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: isSelected
                  ? Colors.white.withValues(alpha: 0.25)
                  : Colors.transparent,
              width: 0.8,
            ),
          ),
          child: Text(
            title,
            style: TextStyle(
              color: isSelected ? Colors.white : _textSecondary,
              fontSize: 11,
              fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSplitsTable() {
    final isImp = UnitPreferencesService.instance.isImperial;
    final displayDistance = isImp
        ? _distanceKm * UnitPreferencesService.kmToMiles
        : _distanceKm;
    final splitsCount = displayDistance.ceil().clamp(1, 42);
    final basePace = isImp
        ? _paceSecondsPerKm / UnitPreferencesService.kmToMiles
        : _paceSecondsPerKm;

    double cumulativeSeconds = 0;
    final splitDurations = List<double>.filled(splitsCount, 0.0);
    final cumulativeByIndex = List<double>.filled(splitsCount, 0.0);
    for (int i = 1; i <= splitsCount; i++) {
      double factor = 1.0;
      if (_strategy == SplitStrategy.negativeSplit) {
        final progress = (i - 1) / (splitsCount > 1 ? (splitsCount - 1) : 1);
        factor = 1.015 - (0.03 * progress);
      } else if (_strategy == SplitStrategy.conservativeStart) {
        if (i <= splitsCount * 0.2) {
          factor = 1.03;
        } else if (i == splitsCount) {
          factor = 0.97;
        }
      }
      final splitDurationSec = basePace * factor;
      cumulativeSeconds += splitDurationSec;
      splitDurations[i - 1] = splitDurationSec;
      cumulativeByIndex[i - 1] = cumulativeSeconds;
    }

    return Container(
      height: (splitsCount * 28.0 + 20.0).clamp(48.0, 180.0),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFF1C1C1E),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _borderSubtle, width: 0.8),
      ),
      child: ListView.builder(
        physics: const BouncingScrollPhysics(),
        itemCount: splitsCount,
        itemBuilder: (context, index) {
          final splitDurationSec = splitDurations[index];
          final cumSec = cumulativeByIndex[index];

          final splitMins = (splitDurationSec / 60).floor();
          final splitSecs = (splitDurationSec % 60).round();
          final splitStr = '$splitMins:${splitSecs.toString().padLeft(2, '0')}';

          final cumHours = (cumSec / 3600).floor();
          final cumMins = ((cumSec % 3600) / 60).floor();
          final cumSecs = (cumSec % 60).round();
          final cumStr = cumHours > 0
              ? '$cumHours:${cumMins.toString().padLeft(2, '0')}:${cumSecs.toString().padLeft(2, '0')}'
              : '$cumMins:${cumSecs.toString().padLeft(2, '0')}';

          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: 8,
              runSpacing: 2,
              children: [
                Text(
                  '${isImp ? 'Mi' : 'Km'} ${index + 1}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    fontFeatures: [ui.FontFeature.tabularFigures()],
                  ),
                ),
                Text(
                  splitStr,
                  style: const TextStyle(
                    color: _brandOrange,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    fontFeatures: [ui.FontFeature.tabularFigures()],
                  ),
                ),
                Text(
                  cumStr,
                  style: const TextStyle(
                    color: _textSecondary,
                    fontSize: 12,
                    fontFeatures: [ui.FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildActionDock() {
    return Row(
      children: [
        IconButton(
          tooltip: 'Copy pace summary',
          onPressed: () {
            HapticFeedback.lightImpact();
            final units = UnitPreferencesService.instance;
            final summary =
                '${'Goal'.tr(context)}: ${units.formatDistance(_distanceKm, decimals: 1)} in ${_hours > 0 ? '$_hours h ' : ''}$_minutes min $_seconds s\n'
                '${'Required pace'.tr(context)}: ${units.formatPaceSecondsPerKm(_paceSecondsPerKm)} (${units.speedInPreferredUnit(_speedKmh).toStringAsFixed(1)} ${units.speedUnit})';
            Clipboard.setData(ClipboardData(text: summary));
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                backgroundColor: const Color(0xFF1E1E22),
                content: Text('Pace splits copied to clipboard'.tr(context)),
              ),
            );
          },
          icon: const Icon(Icons.copy_rounded, color: Colors.white, size: 20),
          style: IconButton.styleFrom(
            backgroundColor: const Color(0xFF1C1C1E),
            padding: const EdgeInsets.all(14),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: const BorderSide(color: _borderSubtle, width: 0.8),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 52),
            child: ElevatedButton.icon(
              onPressed: () {
                HapticFeedback.mediumImpact();
                Navigator.pop(context);
                Navigator.push(
                  context,
                  cyraPageRoute(
                    routeName: '/activity_recording_screen',
                    title: 'Activity Recording',
                    builder: (_) => ActivityRecordingScreen(
                      initialTargetPace: _paceSecondsPerKm,
                    ),
                  ),
                );
              },
              icon: const Icon(Icons.play_arrow_rounded, size: 22),
              label: Text(
                'Run at this pace'.tr(context),
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.2,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: _brandOrange,
                foregroundColor: AppTheme.onSurfaceForBackground(_brandOrange),
                iconColor: AppTheme.onSurfaceForBackground(_brandOrange),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                elevation: 0,
              ).withDualContrastFocus(),
            ),
          ),
        ),
      ],
    );
  }
}
