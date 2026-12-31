import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../localization/app_strings.dart';
import '../../models/habit_models.dart';
import '../../services/habits/habit_service.dart';
import '../../services/performance/performance_center_service.dart';
import '../../services/wellness/sleep_command_service.dart';
import '../cyra/modal_semantics_scope.dart';

/// Quick morning subjective check-in sheet used when wearables are absent or
/// disconnected. Saves directly into `HabitService` and invalidates sleep /
/// performance caches so recovery surfaces update immediately.
class MorningRecoveryCheckInSheet extends StatefulWidget {
  const MorningRecoveryCheckInSheet({super.key, this.onSaved});

  final VoidCallback? onSaved;

  static Future<bool> show(
    BuildContext context, {
    VoidCallback? onSaved,
  }) async {
    HapticFeedback.lightImpact();
    final saved = await showCyraModalBottomSheet<bool>(
      context: context,
      semanticLabel: 'Log morning check-in'.tr(context),
      isScrollControlled: true,
      backgroundColor: const Color(0xFFF2F2F7),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => MorningRecoveryCheckInSheet(onSaved: onSaved),
    );
    return saved == true;
  }

  @override
  State<MorningRecoveryCheckInSheet> createState() =>
      _MorningRecoveryCheckInSheetState();
}

class _MorningRecoveryCheckInSheetState
    extends State<MorningRecoveryCheckInSheet> {
  final HabitService _habitService = HabitService();
  final TextEditingController _rhrController = TextEditingController();

  int _sleepQuality = 3;
  int _energy = 3;
  int _mood = 3;
  int _soreness = 2;
  int _stress = 2;
  double _sleepHours = 7.5;
  bool _includeSleepHours = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _loadExisting();
  }

  Future<void> _loadExisting() async {
    final existing = await _habitService.getCheckInFor(DateTime.now());
    if (existing == null || !mounted) return;
    setState(() {
      _sleepQuality = existing.sleepQuality;
      _energy = existing.energy;
      _mood = existing.mood;
      _soreness = existing.soreness;
      _stress = existing.stress;
      if (existing.sleepMinutes != null && existing.sleepMinutes! > 0) {
        _includeSleepHours = true;
        _sleepHours = (existing.sleepMinutes! / 60).clamp(2.0, 12.0);
      }
      if (existing.restingHr != null && existing.restingHr! > 0) {
        _rhrController.text = existing.restingHr!.round().toString();
      }
    });
  }

  @override
  void dispose() {
    _rhrController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);
    final rawRhr = double.tryParse(
      _rhrController.text.trim().replaceAll(',', '.'),
    );
    final restingHr = rawRhr != null && rawRhr >= 30 && rawRhr <= 140
        ? rawRhr
        : null;
    final checkIn = RecoveryCheckIn(
      date: DateTime.now(),
      energy: _energy,
      mood: _mood,
      soreness: _soreness,
      stress: _stress,
      sleepQuality: _sleepQuality,
      note: '',
      sleepMinutes: _includeSleepHours ? _sleepHours * 60 : null,
      restingHr: restingHr,
    );
    await _habitService.saveRecoveryCheckIn(checkIn);
    SleepCommandService.clearCache();
    PerformanceCenterService.clearCache();
    HapticFeedback.mediumImpact();
    widget.onSaved?.call();
    if (mounted) {
      Navigator.of(context).pop(true);
    }
  }

  Widget _buildScoreRow({
    required String label,
    required int value,
    required ValueChanged<int> onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              label,
              style: const TextStyle(
                color: Color(0xFF1C1C1E),
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
            Text(
              '$value / 5',
              style: const TextStyle(
                color: Color(0xFF6C6C70),
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        Semantics(
          label: label,
          child: Slider(
            value: value.toDouble(),
            min: 1,
            max: 5,
            divisions: 4,
            label: '$value / 5',
            semanticFormatterCallback: (v) => '${v.round()} / 5',
            onChanged: (v) => onChanged(v.round()),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final preview = RecoveryCheckIn(
      date: DateTime.now(),
      energy: _energy,
      mood: _mood,
      soreness: _soreness,
      stress: _stress,
      sleepQuality: _sleepQuality,
      note: '',
    ).readinessSignal;

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.85,
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Semantics(
                  header: true,
                  headingLevel: 2,
                  child: Text(
                    'Log morning check-in'.tr(context),
                    style: const TextStyle(
                      color: Color(0xFF1C1C1E),
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${'Subjective Readiness'.tr(context)}: $preview/100',
                  style: const TextStyle(
                    color: Color(0xFF007AFF),
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 12),
                _buildScoreRow(
                  label: 'Sleep quality'.tr(context),
                  value: _sleepQuality,
                  onChanged: (v) => setState(() => _sleepQuality = v),
                ),
                _buildScoreRow(
                  label: 'Energy'.tr(context),
                  value: _energy,
                  onChanged: (v) => setState(() => _energy = v),
                ),
                _buildScoreRow(
                  label: 'Mood'.tr(context),
                  value: _mood,
                  onChanged: (v) => setState(() => _mood = v),
                ),
                _buildScoreRow(
                  label: 'Soreness'.tr(context),
                  value: _soreness,
                  onChanged: (v) => setState(() => _soreness = v),
                ),
                _buildScoreRow(
                  label: 'Stress'.tr(context),
                  value: _stress,
                  onChanged: (v) => setState(() => _stress = v),
                ),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    'Include sleep duration'.tr(context),
                    style: const TextStyle(
                      color: Color(0xFF1C1C1E),
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  value: _includeSleepHours,
                  onChanged: (v) => setState(() => _includeSleepHours = v),
                ),
                if (_includeSleepHours) ...[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Sleep duration'.tr(context),
                        style: const TextStyle(
                          color: Color(0xFF1C1C1E),
                          fontSize: 14,
                        ),
                      ),
                      Text(
                        '${_sleepHours.toStringAsFixed(1)} h',
                        style: const TextStyle(
                          color: Color(0xFF6C6C70),
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  Semantics(
                    label: 'Sleep duration'.tr(context),
                    child: Slider(
                      value: _sleepHours,
                      min: 2.0,
                      max: 12.0,
                      divisions: 20,
                      label: '${_sleepHours.toStringAsFixed(1)} h',
                      semanticFormatterCallback: (v) =>
                          '${v.toStringAsFixed(1)} h',
                      onChanged: (v) => setState(() => _sleepHours = v),
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                TextField(
                  controller: _rhrController,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(
                    labelText: 'Resting HR (optional, bpm)'.tr(context),
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: _saving ? null : _save,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(50),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: Text('Save'.tr(context)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
