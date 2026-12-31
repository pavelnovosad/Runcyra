import 'package:flutter/material.dart';
import '../cyra/cyra_focusable_tap.dart';
import '../cyra/modal_semantics_scope.dart';
import 'package:flutter/services.dart';

import '../../localization/app_strings.dart';
import '../../models/habit_models.dart';
import '../../models/wellness_snapshot.dart';
import '../../services/habits/habit_impact_service.dart';
import '../../services/habits/habit_service.dart';
import '../../services/wellness/wellness_service.dart';
import 'habit_impact_analytics_sheet.dart';
import '../../theme/app_theme.dart';

/// Interactive WHOOP Habit Impact Journal Sheet for rapid 5-second check-in
/// and viewing personalized correlation cards.
class HabitImpactJournalSheet extends StatefulWidget {
  const HabitImpactJournalSheet({
    super.key,
    this.onSaved,
    this.wellnessService,
  });

  final VoidCallback? onSaved;
  final WellnessService? wellnessService;

  static Future<void> show(BuildContext context, {VoidCallback? onSaved}) {
    HapticFeedback.lightImpact();
    return showCyraModalBottomSheet(
      context: context,
      semanticLabel: 'Habit impact journal'.tr(context),
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => HabitImpactJournalSheet(onSaved: onSaved),
    );
  }

  @override
  State<HabitImpactJournalSheet> createState() =>
      _HabitImpactJournalSheetState();
}

class _HabitImpactJournalSheetState extends State<HabitImpactJournalSheet> {
  final HabitImpactService _service = HabitImpactService.instance;

  HabitCheckInEntry? _todayEntry;
  List<HabitImpactReport> _reports = [];
  bool _isLoading = true;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    final results = await Future.wait([
      _service.getCheckInForDate(DateTime.now()),
      (widget.wellnessService ?? WellnessService.instance).getSnapshot(),
      HabitService().getRecoveryCheckIns(),
    ]);
    final today = results[0] as HabitCheckInEntry;
    final wellness = results[1] as WellnessSnapshot;
    final recoveryCheckIns = results[2] as List<RecoveryCheckIn>;
    final biometrics = _service.buildExternalDailyBiometrics(
      summaries: wellness.dailySummaries,
      checkIns: recoveryCheckIns,
    );
    final reports = await _service.computeImpactReports(
      externalDailyBiometrics: biometrics,
    );

    if (mounted) {
      setState(() {
        _todayEntry = today;
        _reports = reports;
        _isLoading = false;
      });
    }
  }

  Future<void> _toggleHabit(String key, bool value) async {
    HapticFeedback.selectionClick();
    if (_todayEntry == null) return;

    final updated = switch (key) {
      'caffeine' => _todayEntry!.copyWith(caffeineAfter14: value),
      'alcohol' => _todayEntry!.copyWith(alcoholEvening: value),
      'magnesium' => _todayEntry!.copyWith(magnesiumSupplements: value),
      'cold_shower' => _todayEntry!.copyWith(coldShower: value),
      'screens' => _todayEntry!.copyWith(lateScreens: value),
      _ => _todayEntry!,
    };

    setState(() => _todayEntry = updated);
  }

  Future<void> _saveCheckIn() async {
    if (_todayEntry == null || _isSaving) return;

    setState(() => _isSaving = true);
    HapticFeedback.mediumImpact();

    await _service.saveCheckIn(_todayEntry!);
    final wellness = await (widget.wellnessService ?? WellnessService.instance)
        .getSnapshot();
    final recoveryCheckIns = await HabitService().getRecoveryCheckIns();
    final biometrics = _service.buildExternalDailyBiometrics(
      summaries: wellness.dailySummaries,
      checkIns: recoveryCheckIns,
    );
    final refreshedReports = await _service.computeImpactReports(
      externalDailyBiometrics: biometrics,
    );

    if (mounted) {
      setState(() {
        _reports = refreshedReports;
        _isSaving = false;
      });
      widget.onSaved?.call();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(
                Icons.check_circle_rounded,
                color: Color(0xFF248A3D),
                size: 18,
              ),
              const SizedBox(width: 8),
              Text(
                'Morning habits saved to biometric journal'.tr(),
                style: const TextStyle(
                  fontFamily: 'SF Pro Text',
                  color: Color(0xFF1C1C1E),
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
            ],
          ),
          backgroundColor: Colors.white,
          closeIconColor: AppTheme.shellText,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: Colors.black.withValues(alpha: 0.08)),
          ),
          duration: const Duration(seconds: 5),
          showCloseIcon: true,
        ),
      );
    }
  }

  int get _activeCount {
    if (_todayEntry == null) return 0;
    int count = 0;
    if (_todayEntry!.caffeineAfter14) count++;
    if (_todayEntry!.alcoholEvening) count++;
    if (_todayEntry!.magnesiumSupplements) count++;
    if (_todayEntry!.coldShower) count++;
    if (_todayEntry!.lateScreens) count++;
    return count;
  }

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
      child: Container(
        decoration: BoxDecoration(
          color: const Color(0xFFF2F2F7).withValues(alpha: 0.97),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
          border: Border.all(
            color: Colors.black.withValues(alpha: 0.06),
            width: 0.75,
          ),
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 36),
            physics: const BouncingScrollPhysics(),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Minimalist Grab Handle
                Center(
                  child: Container(
                    width: 38,
                    height: 4.5,
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(2.5),
                    ),
                  ),
                ),
                const SizedBox(height: 18),

                // Header Row
                _buildHeader(context),
                const SizedBox(height: 18),

                if (_isLoading)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 48),
                    child: Center(
                      child: Semantics(
                        liveRegion: true,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          semanticsLabel: 'Loading'.tr(),
                          color: const Color(0xFF007AFF),
                        ),
                      ),
                    ),
                  )
                else ...[
                  // Rapid 5 Switches Group
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(
                        color: Colors.black.withValues(alpha: 0.06),
                        width: 0.7,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.04),
                          blurRadius: 12,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: Column(
                      children: [
                        _buildSwitchTile(
                          icon: Icons.coffee_rounded,
                          iconColor: AppTheme.warningAmber,
                          title: 'Caffeine after 2 PM'.tr(context),
                          subtitle:
                              'Coffee, energy drink, or black tea in the afternoon'
                                  .tr(context),
                          value: _todayEntry?.caffeineAfter14 ?? false,
                          onChanged: (v) => _toggleHabit('caffeine', v),
                        ),
                        _buildDivider(),
                        _buildSwitchTile(
                          icon: Icons.local_bar_rounded,
                          iconColor: AppTheme.alertCoral,
                          title: 'Evening alcohol'.tr(context),
                          subtitle: 'Beer, wine, or cocktail before bed'.tr(
                            context,
                          ),
                          value: _todayEntry?.alcoholEvening ?? false,
                          onChanged: (v) => _toggleHabit('alcohol', v),
                        ),
                        _buildDivider(),
                        _buildSwitchTile(
                          icon: Icons.medication_liquid_rounded,
                          iconColor: AppTheme.recoveryEmerald,
                          title: 'Magnesium / Melatonin'.tr(context),
                          subtitle: 'Bisglycinate, zinc, electrolytes at night'
                              .tr(context),
                          value: _todayEntry?.magnesiumSupplements ?? false,
                          onChanged: (v) => _toggleHabit('magnesium', v),
                        ),
                        _buildDivider(),
                        _buildSwitchTile(
                          icon: Icons.ac_unit_rounded,
                          iconColor: AppTheme.strainCyan,
                          title: 'Cold shower / Plunge'.tr(context),
                          subtitle:
                              'Morning or evening cold stimulus for the vagus nerve'
                                  .tr(context),
                          value: _todayEntry?.coldShower ?? false,
                          onChanged: (v) => _toggleHabit('cold_shower', v),
                        ),
                        _buildDivider(),
                        _buildSwitchTile(
                          icon: Icons.smartphone_rounded,
                          iconColor: AppTheme.cardioPink,
                          title: 'Blue light / Phone in bed'.tr(context),
                          subtitle:
                              'Phone or laptop screen < 30 min before sleep'.tr(
                                context,
                              ),
                          value: _todayEntry?.lateScreens ?? false,
                          onChanged: (v) => _toggleHabit('screens', v),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),

                  // Save Button
                  ConstrainedBox(
                    constraints: const BoxConstraints(
                      minWidth: double.infinity,
                      minHeight: 50,
                    ),
                    child: ElevatedButton(
                      onPressed: _isSaving ? null : _saveCheckIn,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.transparent,
                        foregroundColor: Colors.black,
                        elevation: 0,
                        padding: EdgeInsets.zero,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ).withDualContrastFocus(),
                      child: Ink(
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: AppTheme.habitPositiveGradient,
                          ),
                          borderRadius: BorderRadius.circular(16),
                          boxShadow: [
                            BoxShadow(
                              color: AppTheme.recoveryEmerald.withValues(
                                alpha: 0.30,
                              ),
                              blurRadius: 10,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        child: Center(
                          child: _isSaving
                              ? SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: Semantics(
                                    liveRegion: true,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      semanticsLabel: 'Loading'.tr(),
                                      color: Colors.black,
                                    ),
                                  ),
                                )
                              : Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.check_circle_rounded,
                                      color: Colors.black,
                                      size: 19,
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      'Save morning habits'.tr(context),
                                      style: const TextStyle(
                                        fontFamily: 'SF Pro Display',
                                        color: Colors.black,
                                        fontSize: 15,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: -0.2,
                                      ),
                                    ),
                                  ],
                                ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 28),

                  // Correlation Impact Overview Section Header
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 3,
                            height: 14,
                            decoration: BoxDecoration(
                              color: AppTheme.strainCyan,
                              borderRadius: BorderRadius.circular(1.5),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'HABIT IMPACT CORRELATION ANALYSIS'.tr(context),
                            style: const TextStyle(
                              fontFamily: 'SF Pro Text',
                              color: Color(0xFF6C6C70),
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.8,
                            ),
                          ),
                        ],
                      ),
                      CyraFocusableTap(
                        useMaterialInk: true,
                        onTap: () {
                          HapticFeedback.lightImpact();
                          Navigator.pop(context);
                          HabitImpactAnalyticsSheet.show(context);
                        },
                        borderRadius: BorderRadius.circular(8),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 3,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                '30-day chart →'.tr(context),
                                style: TextStyle(
                                  fontFamily: 'SF Pro Text',
                                  color: AppTheme.resolveLightForeground(
                                    AppTheme.strainCyan,
                                    AppTheme.shellBackground,
                                    minRatio: 4.5,
                                  ),
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // Generated Impact Cards
                  if (_reports.isEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 24,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: Colors.black.withValues(alpha: 0.06),
                        ),
                      ),
                      child: Center(
                        child: Column(
                          children: [
                            Icon(
                              Icons.insights_rounded,
                              size: 32,
                              color: const Color(
                                0xFF007AFF,
                              ).withValues(alpha: 0.6),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              'Not enough data for correlation'.tr(context),
                              style: const TextStyle(
                                fontFamily: 'SF Pro Text',
                                color: Color(0xFF1C1C1E),
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Log at least a few days of habits to see their real impact on your recovery and HRV.'
                                  .tr(context),
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontFamily: 'SF Pro Text',
                                color: Color(0xFF6C6C70),
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  else
                    ..._reports.map(_buildImpactCard),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: AppTheme.strainCyan.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: AppTheme.strainCyan.withValues(alpha: 0.25),
                    width: 0.6,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: AppTheme.resolveLightForeground(
                          AppTheme.strainCyan,
                          AppTheme.shellBackground,
                          tintAlpha: 0.10,
                          minRatio: 4.5,
                        ),
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'CYRA PULSE • HABIT JOURNAL'.tr(context),
                      style: TextStyle(
                        fontFamily: 'SF Pro Text',
                        color: AppTheme.resolveLightForeground(
                          AppTheme.strainCyan,
                          AppTheme.shellBackground,
                          tintAlpha: 0.10,
                          minRatio: 4.5,
                        ),
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.8,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Semantics(
                header: true,
                headingLevel: 2,
                child: Text(
                  'Morning Habit Check-in'.tr(context),
                  style: const TextStyle(
                    fontFamily: 'SF Pro Display',
                    color: Color(0xFF1C1C1E),
                    fontSize: 23,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                  ),
                ),
              ),
              const SizedBox(height: 3),
              Row(
                children: [
                  Text(
                    '5-second log to correlate with recovery and HRV'.tr(
                      context,
                    ),
                    style: const TextStyle(
                      fontFamily: 'SF Pro Text',
                      color: Color(0xFF6C6C70),
                      fontSize: 12.5,
                      fontWeight: FontWeight.w400,
                    ),
                  ),
                  if (_activeCount > 0) ...[
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 1.5,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.strainCyan.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        '$_activeCount/5',
                        style: TextStyle(
                          fontFamily: 'SF Pro Text',
                          color: AppTheme.resolveLightForeground(
                            AppTheme.strainCyan,
                            AppTheme.shellBackground,
                            tintAlpha: 0.14,
                            minRatio: 4.5,
                          ),
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Tooltip(
          message: 'Close',
          excludeFromSemantics: true,
          child: Semantics(
            button: true,
            label: 'Close',
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () {
                  HapticFeedback.lightImpact();
                  Navigator.pop(context);
                },
                borderRadius: BorderRadius.circular(18),
                child: Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.black.withValues(alpha: 0.06),
                    border: Border.all(
                      color: Colors.black.withValues(alpha: 0.08),
                      width: 0.6,
                    ),
                  ),
                  child: const Icon(
                    Icons.close_rounded,
                    color: Color(0xFF1C1C1E),
                    size: 18,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSwitchTile({
    required IconData icon,
    required Color iconColor,
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: iconColor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(11),
              border: Border.all(
                color: iconColor.withValues(alpha: 0.22),
                width: 0.5,
              ),
            ),
            child: Center(
              child: Icon(
                icon,
                color: AppTheme.resolveLightForeground(
                  iconColor,
                  AppTheme.shellSurface,
                  tintAlpha: 0.12,
                  minRatio: 3.0,
                ),
                size: 18,
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontFamily: 'SF Pro Text',
                    color: Color(0xFF1C1C1E),
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontFamily: 'SF Pro Text',
                    color: Color(0xFF6C6C70),
                    fontSize: 11,
                    fontWeight: FontWeight.w400,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Semantics(
            label: title,
            child: Switch.adaptive(
              value: value,
              onChanged: onChanged,
              activeThumbColor: Colors.white,
              activeTrackColor: AppTheme.resolveLightForeground(
                iconColor,
                AppTheme.shellSurface,
                minRatio: 4.5,
              ),
              inactiveThumbColor: Colors.white,
              inactiveTrackColor: AppTheme.sliderTrackBorderColor,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDivider() {
    return Divider(
      height: 1,
      thickness: 0.5,
      color: Colors.black.withValues(alpha: 0.07),
      indent: 68,
    );
  }

  Widget _buildImpactCard(HabitImpactReport report) {
    final Color badgeColor = report.isPositive
        ? AppTheme.recoveryEmerald
        : AppTheme.alertCoral;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: Colors.black.withValues(alpha: 0.06),
          width: 0.6,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(11),
                  color: badgeColor.withValues(alpha: 0.12),
                  border: Border.all(
                    color: badgeColor.withValues(alpha: 0.24),
                    width: 0.6,
                  ),
                ),
                child: Center(
                  child: Icon(
                    report.icon,
                    color: AppTheme.resolveLightForeground(
                      badgeColor,
                      AppTheme.shellSurface,
                      tintAlpha: 0.12,
                      minRatio: 3.0,
                    ),
                    size: 18,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      report.title,
                      style: const TextStyle(
                        fontFamily: 'SF Pro Display',
                        color: Color(0xFF1C1C1E),
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.2,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: badgeColor.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            '${report.isPositive ? '+' : ''}${report.recoveryDeltaPercent} % Recovery',
                            style: TextStyle(
                              fontFamily: 'SF Pro Text',
                              color: AppTheme.resolveLightForeground(
                                badgeColor,
                                AppTheme.shellSurface,
                                tintAlpha: 0.14,
                                minRatio: 4.5,
                              ),
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF2F2F7),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            '${report.hrvDeltaMs > 0 ? '+' : ''}${report.hrvDeltaMs} ms HRV',
                            style: const TextStyle(
                              fontFamily: 'SF Pro Text',
                              color: Color(0xFF6C6C70),
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xFFF2F2F7),
              borderRadius: BorderRadius.circular(10),
              border: Border(
                left: BorderSide(
                  color: badgeColor.withValues(alpha: 0.6),
                  width: 2.5,
                ),
              ),
            ),
            child: Text(
              report.detail,
              style: const TextStyle(
                fontFamily: 'SF Pro Text',
                color: Color(0xFF48484A),
                fontSize: 11.5,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
