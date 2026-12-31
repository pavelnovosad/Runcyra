import 'package:flutter/material.dart';
import '../../widgets/cyra/cyra_selector_group.dart';
import '../../widgets/cyra/modal_semantics_scope.dart';
import '../../widgets/cyra/cyra_refresh_scope.dart';
import 'package:intl/intl.dart';

import '../../models/habit_models.dart';
import '../../services/habits/habit_service.dart';
import '../../localization/app_strings.dart';
import '../../widgets/common/accessible_stepper_scope.dart';
import '../../widgets/cyra/cyra_focusable_tap.dart';
import '../../theme/app_theme.dart';

class HabitsCommandScreen extends StatefulWidget {
  const HabitsCommandScreen({super.key});

  @override
  State<HabitsCommandScreen> createState() => _HabitsCommandScreenState();
}

class _HabitsCommandScreenState extends State<HabitsCommandScreen> {
  final HabitService _habitService = HabitService();
  final TextEditingController _checkInNoteController = TextEditingController();

  HabitsDashboardSnapshot? _snapshot;
  bool _isLoading = true;

  double _energy = 3;
  double _mood = 3;
  double _soreness = 3;
  double _stress = 3;
  double _sleepQuality = 3;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _checkInNoteController.dispose();
    super.dispose();
  }

  Future<void> _load({bool forceRefresh = false}) async {
    setState(() => _isLoading = true);
    final snapshot = await _habitService.getDashboardSnapshot(
      forceRefresh: forceRefresh,
    );
    final todayCheckIn = await _habitService.getCheckInFor(DateTime.now());
    if (!mounted) {
      return;
    }
    _hydrateCheckIn(todayCheckIn);
    setState(() {
      _snapshot = snapshot;
      _isLoading = false;
    });
  }

  void _hydrateCheckIn(RecoveryCheckIn? checkIn) {
    _energy = (checkIn?.energy ?? 3).toDouble();
    _mood = (checkIn?.mood ?? 3).toDouble();
    _soreness = (checkIn?.soreness ?? 3).toDouble();
    _stress = (checkIn?.stress ?? 3).toDouble();
    _sleepQuality = (checkIn?.sleepQuality ?? 3).toDouble();
    _checkInNoteController.text = checkIn?.note ?? '';
  }

  static const Color _bgGrouped = Color(0xFFF2F2F7);
  static const Color _cardSurface = Colors.white;
  static const Color _inkPrimary = Color(0xFF1C1C1E);
  static const Color _inkSecondary = Color(0xFF6C6C70);
  static const Color _inkTertiary = Color(0xFF8E8E93);
  static const Color _accentBlue = Color(0xFF007AFF);
  static const Color _accentGreen = Color(0xFF248A3D);
  static const Color _accentAmber = Color(0xFFD97706);

  BoxDecoration _appleCardDecoration({Color? borderColor}) {
    return BoxDecoration(
      color: _cardSurface,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(
        color: borderColor ?? Colors.black.withValues(alpha: 0.06),
        width: 0.8,
      ),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.04),
          blurRadius: 12,
          offset: const Offset(0, 4),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final snapshot = _snapshot;
    return CyraRefreshScope(
      onRefresh: () => _load(forceRefresh: true),
      child: Scaffold(
        backgroundColor: _bgGrouped,
        body: SafeArea(
          child: _isLoading
              ? Center(
                  child: Semantics(
                    liveRegion: true,
                    child: CircularProgressIndicator(
                      color: _accentBlue,
                      semanticsLabel: 'Loading'.tr(),
                    ),
                  ),
                )
              : RefreshIndicator(
                  color: _accentBlue,
                  backgroundColor: _cardSurface,
                  onRefresh: () => _load(forceRefresh: true),
                  child: ListView(
                    physics: const BouncingScrollPhysics(
                      parent: AlwaysScrollableScrollPhysics(),
                    ),
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
                    children: [
                      _buildHeader(snapshot),
                      const SizedBox(height: 16),
                      if (snapshot != null) ...[
                        _buildStatsRow(snapshot),
                        const SizedBox(height: 16),
                        _buildCheckInCard(),
                        const SizedBox(height: 16),
                        _buildHabitsSection(snapshot),
                        const SizedBox(height: 16),
                        _buildBuilderCard(snapshot),
                      ],
                    ],
                  ),
                ),
        ),
      ),
    );
  }

  Widget _buildHeader(HabitsDashboardSnapshot? snapshot) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: _appleCardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _ghostButton(
                icon: Icons.arrow_back_rounded,
                label: 'Back',
                onTap: () => Navigator.of(context).pop(),
              ),
              const Spacer(),
              CyraRefreshButton(
                onRefresh: () => _load(forceRefresh: true),
                visualSize: 36,
              ),
              const SizedBox(width: 8),
              _ghostButton(
                icon: Icons.add_rounded,
                label: 'New habit',
                onTap: _openCreateHabitSheet,
                isPrimary: true,
              ),
            ],
          ),
          const SizedBox(height: 18),
          Semantics(
            header: true,
            headingLevel: 1,
            child: Text(
              'Habits & Check-ins Command'.tr(),
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                color: _inkPrimary,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.3,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'This layer makes your app feel coached without paying for AI: daily control, weekly consistency, recovery friction, and behavioural follow-through in one place.'
                .tr(),
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: _inkSecondary,
              height: 1.48,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            snapshot?.latestCheckIn == null
                ? 'No recovery check-in yet today'
                : 'Latest check-in ${DateFormat('HH:mm').format(snapshot!.latestCheckIn!.date)} • signal ${snapshot.latestCheckIn!.readinessSignal}/100',
            style: const TextStyle(
              color: _accentBlue,
              fontWeight: FontWeight.w700,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatsRow(HabitsDashboardSnapshot snapshot) {
    return Row(
      children: [
        Expanded(
          child: _statTile(
            label: 'Today complete',
            value: '${(snapshot.completionRate * 100).round()}%',
            accent: _accentGreen,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _statTile(
            label: 'Active streaks',
            value: '${snapshot.activeStreaks}',
            accent: _accentAmber,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _statTile(
            label: 'Best streak',
            value: '${snapshot.bestStreak}',
            accent: _accentBlue,
          ),
        ),
      ],
    );
  }

  Widget _buildCheckInCard() {
    final preview = RecoveryCheckIn(
      date: DateTime.now(),
      energy: _energy.round(),
      mood: _mood.round(),
      soreness: _soreness.round(),
      stress: _stress.round(),
      sleepQuality: _sleepQuality.round(),
      note: _checkInNoteController.text,
    );

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: _appleCardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Daily recovery check-in'.tr(),
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    color: _inkPrimary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: _signalColor(
                    preview.readinessSignal,
                  ).withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      _signalIcon(preview.readinessSignal),
                      size: 14,
                      color: _signalColor(preview.readinessSignal),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '${preview.readinessSignal}/100 · ${_signalLabel(preview.readinessSignal)}',
                      style: TextStyle(
                        color: _signalColor(preview.readinessSignal),
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'A fast self-check helps explain noisy recovery days and gives you the same behavioural depth as coaching apps, without backend AI cost.'
                .tr(),
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: _inkSecondary,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 16),
          _slider(
            'Energy',
            _energy,
            (value) => setState(() => _energy = value),
          ),
          _slider('Mood', _mood, (value) => setState(() => _mood = value)),
          _slider(
            'Soreness',
            _soreness,
            (value) => setState(() => _soreness = value),
            inverse: true,
          ),
          _slider(
            'Stress',
            _stress,
            (value) => setState(() => _stress = value),
            inverse: true,
          ),
          _slider(
            'Sleep quality',
            _sleepQuality,
            (value) => setState(() => _sleepQuality = value),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _checkInNoteController,
            minLines: 2,
            maxLines: 4,
            style: const TextStyle(color: _inkPrimary),
            decoration: InputDecoration(
              labelText: 'Optional note',
              hintText:
                  'Optional note: travel, late meal, soreness pattern, work stress...',
              hintStyle: const TextStyle(color: _inkTertiary),
              filled: true,
              fillColor: _bgGrouped,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: AppTheme.inputBorderColor),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: AppTheme.inputBorderColor),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: _accentBlue),
              ),
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: _accentBlue,
                foregroundColor: AppTheme.onSurfaceForBackground(_accentBlue),
                iconColor: AppTheme.onSurfaceForBackground(_accentBlue),
                padding: const EdgeInsets.symmetric(vertical: 13),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ).withDualContrastFocus(),
              onPressed: _saveCheckIn,
              icon: const Icon(Icons.favorite_rounded),
              label: Text('Save today\'s check-in'.tr()),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHabitsSection(HabitsDashboardSnapshot snapshot) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Today\'s operating habits'.tr(),
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
            color: _inkPrimary,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Not just checkboxes. Each habit keeps a target, streak, and weekly consistency so execution is obvious at a glance.'
              .tr(),
          style: Theme.of(
            context,
          ).textTheme.bodyMedium?.copyWith(color: _inkSecondary, height: 1.45),
        ),
        const SizedBox(height: 12),
        ...snapshot.progress.map(
          (progress) => Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(16),
            decoration: _appleCardDecoration(
              borderColor: progress.habit.color.withValues(alpha: 0.25),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        color: progress.habit.color.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(
                        progress.habit.icon,
                        color: progress.habit.color,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            progress.habit.name,
                            style: Theme.of(context).textTheme.titleMedium
                                ?.copyWith(
                                  color: _inkPrimary,
                                  fontWeight: FontWeight.w700,
                                ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            progress.habit.description,
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(color: _inkSecondary, height: 1.4),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      '${progress.completedToday}/${progress.target}',
                      style: TextStyle(
                        color: progress.habit.color,
                        fontWeight: FontWeight.w800,
                        fontSize: 18,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: LinearProgressIndicator(
                    value: progress.progress,
                    minHeight: 8,
                    color: progress.habit.color,
                    backgroundColor: AppTheme.progressTrackColor,
                    semanticsLabel: progress.habit.name,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    _miniPill(
                      icon: Icons.local_fire_department_rounded,
                      label: '${progress.currentStreak} streak',
                    ),
                    const SizedBox(width: 8),
                    _miniPill(
                      icon: Icons.insights_rounded,
                      label:
                          '${(progress.weeklyConsistency * 100).round()}% week',
                    ),
                    const Spacer(),
                    AccessibleStepperScope(
                      label: progress.habit.name,
                      valueText:
                          '${progress.completedToday}/${progress.target}',
                      decreasedValueText: progress.completedToday > 0
                          ? '${progress.completedToday - 1}/${progress.target}'
                          : null,
                      increasedValueText:
                          progress.completedToday < progress.target
                          ? '${progress.completedToday + 1}/${progress.target}'
                          : null,
                      onDecrease: progress.completedToday > 0
                          ? () => _updateHabitProgress(progress, -1)
                          : null,
                      onIncrease: progress.completedToday < progress.target
                          ? () => _updateHabitProgress(progress, 1)
                          : null,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton.filledTonal(
                            tooltip: 'Decrease {label}'.trWith({
                              'label': progress.habit.name,
                            }),
                            onPressed: progress.completedToday > 0
                                ? () => _updateHabitProgress(progress, -1)
                                : null,
                            icon: const Icon(Icons.remove_rounded),
                          ),
                          const SizedBox(width: 8),
                          IconButton.filled(
                            tooltip: 'Increase {label}'.trWith({
                              'label': progress.habit.name,
                            }),
                            style: IconButton.styleFrom(
                              backgroundColor: _accentBlue,
                              foregroundColor: Colors.white,
                            ),
                            onPressed: progress.completedToday < progress.target
                                ? () => _updateHabitProgress(progress, 1)
                                : null,
                            icon: const Icon(Icons.add_rounded),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildBuilderCard(HabitsDashboardSnapshot snapshot) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: _appleCardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Build your own operating system'.tr(),
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              color: _inkPrimary,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Custom habits let you turn coaching process into product: sunlight, caffeine cutoff, protein feedings, rehab work, breathwork, or any repeatable behaviour that moves outcomes.'
                .tr(),
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: _inkSecondary,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: snapshot.habits
                .take(4)
                .map(
                  (habit) => Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: habit.color.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      habit.name,
                      style: TextStyle(
                        color: habit.color,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: _openCreateHabitSheet,
              style: OutlinedButton.styleFrom(
                foregroundColor: _accentBlue,
                side: BorderSide(
                  color: AppTheme.accentBorderColor(
                    _accentBlue,
                    surface: AppTheme.shellSurface,
                  ),
                ),
                padding: const EdgeInsets.symmetric(vertical: 13),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ).withFocusRingSide(),
              icon: const Icon(Icons.add_task_rounded),
              label: Text('Create custom habit'.tr()),
            ),
          ),
        ],
      ),
    );
  }

  Widget _slider(
    String label,
    double value,
    ValueChanged<double> onChanged, {
    bool inverse = false,
  }) {
    final shown = value.round();
    final score = inverse ? 6 - shown : shown;
    final color = _signalColor(score * 20);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        children: [
          Row(
            children: [
              Text(
                label,
                style: const TextStyle(
                  color: _inkPrimary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const Spacer(),
              Icon(_signalIcon(score * 20), size: 14, color: color),
              const SizedBox(width: 4),
              Text(
                '$shown/5 · ${_signalLabel(score * 20)}',
                style: TextStyle(color: color, fontWeight: FontWeight.w800),
              ),
            ],
          ),
          Semantics(
            label: 'Habit score',
            child: Slider(
              semanticFormatterCallback: (double v) => v == v.roundToDouble()
                  ? '${v.round()}'
                  : v.toStringAsFixed(1),
              value: value,
              min: 1,
              max: 5,
              divisions: 4,
              activeColor: color,
              inactiveColor: const Color(0xFFE5E5EA),
              onChanged: onChanged,
            ),
          ),
        ],
      ),
    );
  }

  Widget _miniPill({required IconData icon, required String label}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: _bgGrouped,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: _inkSecondary, size: 14),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(
              color: _inkSecondary,
              fontWeight: FontWeight.w700,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  Widget _statTile({
    required String label,
    required String value,
    required Color accent,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: _appleCardDecoration(
        borderColor: accent.withValues(alpha: 0.25),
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
              fontWeight: FontWeight.w600,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: TextStyle(
              color: accent,
              fontWeight: FontWeight.w800,
              fontSize: 22,
            ),
          ),
        ],
      ),
    );
  }

  Widget _ghostButton({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    bool isPrimary = false,
  }) {
    return CyraFocusableTap(
      useMaterialInk: true,
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Ink(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: isPrimary ? _accentBlue.withValues(alpha: 0.12) : _bgGrouped,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isPrimary
                ? const Color(0xFF005FC6)
                : const Color(0xFF7A7A80),
            width: 1.0,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              color: isPrimary ? const Color(0xFF005FC6) : _inkPrimary,
              size: 18,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                color: isPrimary ? _accentBlue : _inkPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Color _signalColor(int score) {
    if (score >= 75) {
      return _accentGreen;
    }
    if (score >= 55) {
      return _accentAmber;
    }
    return const Color(0xFFFF3B30);
  }

  IconData _signalIcon(int score) {
    if (score >= 75) {
      return Icons.trending_up_rounded;
    }
    if (score >= 55) {
      return Icons.trending_flat_rounded;
    }
    return Icons.trending_down_rounded;
  }

  String _signalLabel(int score) {
    if (score >= 75) {
      return 'OK';
    }
    if (score >= 55) {
      return 'MID';
    }
    return 'LOW';
  }

  Future<void> _updateHabitProgress(HabitProgress progress, int delta) async {
    final next = (progress.completedToday + delta).clamp(0, progress.target);
    await _habitService.logHabit(
      habitId: progress.habit.id,
      date: DateTime.now(),
      completedCount: next,
    );
    await _load();
  }

  Future<void> _saveCheckIn() async {
    final checkIn = RecoveryCheckIn(
      date: DateTime.now(),
      energy: _energy.round(),
      mood: _mood.round(),
      soreness: _soreness.round(),
      stress: _stress.round(),
      sleepQuality: _sleepQuality.round(),
      note: _checkInNoteController.text.trim(),
    );
    await _habitService.saveRecoveryCheckIn(checkIn);
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('Recovery check-in saved.'.tr())));
    await _load();
  }

  Future<void> _openCreateHabitSheet() async {
    final nameController = TextEditingController();
    final descriptionController = TextEditingController();
    HabitFrequency frequency = HabitFrequency.daily;
    double targetCount = 1;
    Color selectedColor = const Color(0xFF38BDF8);
    IconData selectedIcon = Icons.bolt_rounded;
    String? nameError;
    String? descriptionError;

    final created = await showCyraModalBottomSheet<bool>(
      context: context,
      semanticLabel: 'Create custom habit'.tr(context),
      isScrollControlled: true,
      backgroundColor: _cardSurface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) => Padding(
            padding: EdgeInsets.fromLTRB(
              16,
              18,
              16,
              MediaQuery.of(context).viewInsets.bottom + 18,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  header: true,
                  headingLevel: 2,
                  child: Text(
                    'Create custom habit'.tr(),
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      color: _inkPrimary,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: nameController,
                  style: const TextStyle(color: _inkPrimary),
                  onChanged: (_) {
                    if (nameError != null) {
                      setModalState(() => nameError = null);
                    }
                  },
                  decoration: _inputDecoration(
                    'Habit name',
                    errorText: nameError,
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: descriptionController,
                  style: const TextStyle(color: _inkPrimary),
                  onChanged: (_) {
                    if (descriptionError != null) {
                      setModalState(() => descriptionError = null);
                    }
                  },
                  decoration: _inputDecoration(
                    'Short description',
                    errorText: descriptionError,
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<HabitFrequency>(
                  initialValue: frequency,
                  dropdownColor: _cardSurface,
                  decoration: _inputDecoration('Frequency'),
                  items: HabitFrequency.values
                      .map(
                        (item) => DropdownMenuItem(
                          value: item,
                          child: Text(
                            item.label,
                            style: const TextStyle(color: _inkPrimary),
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (value) {
                    if (value == null) return;
                    setModalState(() => frequency = value);
                  },
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Target count: {count}'.trWith({
                          'count': targetCount.round(),
                        }),
                        style: const TextStyle(
                          color: _inkPrimary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 180,
                      child: Semantics(
                        label: 'Habit target count',
                        child: Slider(
                          semanticFormatterCallback: (double v) =>
                              v == v.roundToDouble()
                              ? '${v.round()}'
                              : v.toStringAsFixed(1),
                          value: targetCount,
                          min: 1,
                          max: frequency == HabitFrequency.daily ? 5 : 7,
                          divisions: frequency == HabitFrequency.daily ? 4 : 6,
                          onChanged: (value) {
                            setModalState(() => targetCount = value);
                          },
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                CyraSelectorGroup.radio(
                  child: Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: _habitPalette.map((option) {
                      final selected =
                          selectedColor.toARGB32() == option.color.toARGB32();
                      return CyraFocusableTap(
                        selected: selected,
                        semanticLabel: option.label.tr(context),
                        onTap: () => setModalState(() {
                          selectedColor = option.color;
                          selectedIcon = option.icon;
                        }),
                        child: Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            color: option.color.withValues(
                              alpha: selected ? 0.22 : 0.12,
                            ),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: selected
                                  ? option.color
                                  : Colors.black.withValues(alpha: 0.08),
                              width: selected ? 1.5 : 0.8,
                            ),
                          ),
                          child: Icon(option.icon, color: option.color),
                        ),
                      );
                    }).toList(),
                  ),
                ),
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () async {
                      final name = nameController.text.trim();
                      final description = descriptionController.text.trim();
                      if (name.isEmpty || description.isEmpty) {
                        setModalState(() {
                          nameError = name.isEmpty
                              ? 'This field is required.'.tr(context)
                              : null;
                          descriptionError = description.isEmpty
                              ? 'This field is required.'.tr(context)
                              : null;
                        });
                        return;
                      }
                      final habit = HabitDefinition(
                        id: 'habit_${DateTime.now().millisecondsSinceEpoch}',
                        name: name,
                        description: description,
                        frequency: frequency,
                        targetCount: targetCount.round(),
                        iconCodePoint: selectedIcon.codePoint,
                        iconFontFamily: selectedIcon.fontFamily,
                        colorValue: selectedColor.toARGB32(),
                        createdAt: DateTime.now(),
                      );
                      await _habitService.saveHabit(habit);
                      if (!context.mounted) {
                        return;
                      }
                      Navigator.of(context).pop(true);
                    },
                    child: Text('Save habit'.tr()),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );

    nameController.dispose();
    descriptionController.dispose();

    if (created == true) {
      await _load();
    }
  }

  InputDecoration _inputDecoration(String label, {String? errorText}) {
    return InputDecoration(
      labelText: label,
      errorText: errorText,
      labelStyle: const TextStyle(color: _inkSecondary),
      filled: true,
      fillColor: _bgGrouped,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: AppTheme.inputBorderColor),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: AppTheme.inputBorderColor),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: _accentBlue),
      ),
    );
  }
}

class _HabitPaletteOption {
  const _HabitPaletteOption(this.icon, this.color, this.label);

  final IconData icon;
  final Color color;
  final String label;
}

const List<_HabitPaletteOption> _habitPalette = <_HabitPaletteOption>[
  _HabitPaletteOption(Icons.bolt_rounded, Color(0xFF38BDF8), 'Energy'),
  _HabitPaletteOption(Icons.water_drop_rounded, Color(0xFF0EA5E9), 'Hydration'),
  _HabitPaletteOption(Icons.bedtime_rounded, Color(0xFF6366F1), 'Sleep'),
  _HabitPaletteOption(
    Icons.self_improvement_rounded,
    Color(0xFF22C55E),
    'Recovery',
  ),
  _HabitPaletteOption(
    Icons.fitness_center_rounded,
    Color(0xFFF97316),
    'Strength',
  ),
  _HabitPaletteOption(Icons.wb_sunny_rounded, Color(0xFFEAB308), 'Morning'),
];
