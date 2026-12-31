import 'dart:ui' as ui;
import '../../widgets/cyra/cyra_refresh_scope.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../localization/app_strings.dart';
import '../../models/athlete_identity_profile.dart';
import '../../theme/app_theme.dart';
import '../../models/performance_center_snapshot.dart';
import '../../models/recovery_center_models.dart';
import '../../models/user_profile.dart';
import '../../services/performance/performance_center_service.dart';
import '../../services/recovery/recovery_center_service.dart';
import '../../services/setup/athlete_identity_service.dart';
import '../nutrition/nutrition_screen.dart';
import '../training/training_plan_screen.dart';
import 'device_signal_command_screen.dart';
import 'health_records_vault_screen.dart';
import 'sleep_command_center_screen.dart';
import '../../widgets/cyra/cyra_focusable_tap.dart';
import '../../widgets/cyra/semantic_heading.dart';
import '../../widgets/cyra/cyra_route_title.dart';
import '../../widgets/wellness/morning_recovery_check_in_sheet.dart';

/// Clean Apple Human Interface Guidelines (HIG) Recovery Center.
/// Minimalist modern athletic telemetry standard — zero AI clichés, zero glow clutter.
class RecoveryCenterScreen extends StatefulWidget {
  const RecoveryCenterScreen({super.key, required this.profile});

  final UserProfile profile;

  @override
  State<RecoveryCenterScreen> createState() => _RecoveryCenterScreenState();
}

class _RecoveryCenterScreenState extends State<RecoveryCenterScreen> {
  // Apple OLED & Surface Design Tokens
  static const Color _bgOLED = Color(0xFF000000);
  static const Color _cardBg = AppTheme.primaryLightGray;
  static const Color _cardElevated = Color(0xFF1C1C1E);
  static const Color _borderColor = Color(0x14FFFFFF); // 0.08 alpha
  static const Color _textPrimary = Colors.white;
  static const Color _textSecondary = Color(0xFF8E8E93);
  static const Color _textTertiary = Color(0xFF636366);

  // Semantic Biometric Zone Accents
  static const Color _colorProtect = Color(0xFFFF453A); // Apple Red (0-54)
  static const Color _colorStabilise = Color(0xFFFF9F0A); // Apple Amber (55-67)
  static const Color _colorBuild = Color(0xFF64D2FF); // Apple Sky Cyan (68-81)
  static const Color _colorPress = Color(0xFF30D158); // Apple Green (82-100)

  final PerformanceCenterService _performanceService =
      PerformanceCenterService();
  final RecoveryCenterService _recoveryService = const RecoveryCenterService();
  final AthleteIdentityService _identityService = AthleteIdentityService();

  AthleteIdentityProfile? _identity;
  PerformanceCenterSnapshot? _performance;
  RecoveryCenterSnapshot? _snapshot;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool forceRefresh = false}) async {
    setState(() => _isLoading = true);
    final results = await Future.wait([
      _identityService.load(fallbackName: widget.profile.name),
      _performanceService.build(
        profile: widget.profile,
        forceRefresh: forceRefresh,
      ),
    ]);
    final identity = results[0] as AthleteIdentityProfile;
    final performance = results[1] as PerformanceCenterSnapshot;
    final snapshot = _recoveryService.build(performance: performance);
    if (!mounted) {
      return;
    }
    setState(() {
      _identity = identity;
      _performance = performance;
      _snapshot = snapshot;
      _isLoading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final snapshot = _snapshot;
    final accent = _accent(snapshot?.score ?? 0);

    return CyraRefreshScope(
      onRefresh: () => _load(forceRefresh: true),
      child: Scaffold(
        backgroundColor: _bgOLED,
        body: SafeArea(
          child: _isLoading
              ? Center(
                  child: Semantics(
                    liveRegion: true,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      semanticsLabel: 'Loading'.tr(),
                      valueColor: const AlwaysStoppedAnimation<Color>(
                        _colorBuild,
                      ),
                    ),
                  ),
                )
              : RefreshIndicator(
                  color: _colorBuild,
                  backgroundColor: _cardElevated,
                  onRefresh: () => _load(forceRefresh: true),
                  child: ListView(
                    physics: const BouncingScrollPhysics(
                      parent: AlwaysScrollableScrollPhysics(),
                    ),
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 36),
                    children: [
                      _buildTopBar(),
                      const SizedBox(height: 18),
                      if (snapshot != null) ...[
                        _buildHero(snapshot, accent),
                        const SizedBox(height: 16),
                        _buildReadinessCard(snapshot),
                        if (!(_performance?.wellnessSnapshot.isLive ??
                            false)) ...[
                          const SizedBox(height: 12),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: FilledButton.icon(
                              onPressed: () async {
                                final saved =
                                    await MorningRecoveryCheckInSheet.show(
                                      context,
                                    );
                                if (saved && mounted) {
                                  await _load(forceRefresh: true);
                                }
                              },
                              icon: const Icon(
                                Icons.edit_note_rounded,
                                size: 18,
                              ),
                              label: Text('Log morning check-in'.tr(context)),
                            ),
                          ),
                        ],
                        const SizedBox(height: 16),
                        _buildMetricsGrid(snapshot),
                        const SizedBox(height: 16),
                        _buildVitalsRow(snapshot),
                        const SizedBox(height: 24),
                        _buildActions(snapshot),
                        if (_performance != null) ...[
                          const SizedBox(height: 24),
                          _buildDeepContext(_performance!),
                        ],
                      ],
                    ],
                  ),
                ),
        ),
      ),
    );
  }

  Widget _buildTopBar() {
    return Row(
      children: [
        Semantics(
          button: true,
          label: 'Back'.tr(context),
          child: _TouchScale(
            onTap: () {
              HapticFeedback.lightImpact();
              Navigator.of(context).pop();
            },
            child: SizedBox(
              width: 44,
              height: 44,
              child: Center(
                child: Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white.withValues(alpha: 0.06),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.12),
                      width: 0.8,
                    ),
                  ),
                  child: const Center(
                    child: Icon(
                      Icons.chevron_left_rounded,
                      color: Colors.white,
                      size: 22,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            children: [
              Text(
                'RECOVERY TELEMETRY'.tr(),
                style: const TextStyle(
                  color: _textSecondary,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.8,
                ),
              ),
              const SizedBox(height: 2),
              Semantics(
                header: true,
                headingLevel: 1,
                child: Text(
                  'Recovery Center'.tr(),
                  style: const TextStyle(
                    color: _textPrimary,
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.3,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Semantics(
          button: true,
          label: 'Refresh'.tr(context),
          child: _TouchScale(
            onTap: () {
              HapticFeedback.lightImpact();
              _load();
            },
            child: SizedBox(
              width: 44,
              height: 44,
              child: Center(
                child: Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white.withValues(alpha: 0.06),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.12),
                      width: 0.8,
                    ),
                  ),
                  child: const Center(
                    child: Icon(
                      Icons.refresh_rounded,
                      color: Colors.white,
                      size: 19,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildHero(RecoveryCenterSnapshot snapshot, Color accent) {
    final athleteName = _identity?.athleteName.trim();
    final headerTag = athleteName != null && athleteName.isNotEmpty
        ? '$athleteName • RECOVERY LANE'
        : 'ATHLETE RECOVERY LANE';

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: _borderColor, width: 0.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header status row
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: accent,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    headerTag.toUpperCase(),
                    style: const TextStyle(
                      color: _textSecondary,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.6,
                    ),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 9,
                  vertical: 3.5,
                ),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  snapshot.label.toUpperCase(),
                  style: TextStyle(
                    color: accent,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.6,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Main numeric score lockup
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                '${snapshot.score}',
                style: TextStyle(
                  color: accent,
                  fontSize: 52,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -1.5,
                  height: 1.0,
                  fontFeatures: const [ui.FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(width: 4),
              const Text(
                '/100',
                style: TextStyle(
                  color: _textSecondary,
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  letterSpacing: -0.2,
                  fontFeatures: [ui.FontFeature.tabularFigures()],
                ),
              ),
              const Spacer(),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    _labelHeadline(snapshot.label),
                    style: const TextStyle(
                      color: _textPrimary,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.3,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    _scoreSubtitle(snapshot.score),
                    style: const TextStyle(
                      color: _textSecondary,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 18),

          // Segmented biometric recovery spectrum
          _RecoverySpectrumBar(score: snapshot.score),
          const SizedBox(height: 18),

          // Editorial guidance summary
          Text(
            snapshot.summary,
            style: const TextStyle(
              color: Color(0xFFE5E5EA),
              fontSize: 14,
              height: 1.45,
              fontWeight: FontWeight.w400,
            ),
          ),
          const SizedBox(height: 14),

          // Actionable Key Lever
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.04),
              borderRadius: BorderRadius.circular(12),
              border: Border(left: BorderSide(color: accent, width: 2.5)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.lightbulb_outline_rounded,
                  size: 16,
                  color: _textSecondary,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    snapshot.primaryMessage,
                    style: const TextStyle(
                      color: Color(0xFFD1D1D6),
                      fontSize: 13,
                      height: 1.4,
                      fontWeight: FontWeight.w400,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildReadinessCard(RecoveryCenterSnapshot snapshot) {
    final score = snapshot.safeReadinessScore;
    final status = snapshot.safeReadinessStatus;
    final accent = score >= 70
        ? _colorPress
        : (score >= 45 ? _colorStabilise : _colorProtect);

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _borderColor, width: 0.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.bolt_rounded,
                    size: 14,
                    color: Color(0xFF30D158),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'DAILY READINESS'.tr(),
                    style: const TextStyle(
                      color: _textSecondary,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.6,
                    ),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  '$score% • ${_readinessBadge(score)}',
                  style: TextStyle(
                    color: accent,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            status.isNotEmpty
                ? status
                : 'Recovery is asking for a lighter hand today'.tr(),
            style: const TextStyle(
              color: _textPrimary,
              fontSize: 15,
              fontWeight: FontWeight.w600,
              height: 1.35,
              letterSpacing: -0.2,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Biometric estimate of your autonomic nervous system (HRV, resting HR, sleep).'
                .tr(),
            style: const TextStyle(
              color: _textSecondary,
              fontSize: 12.5,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 14),
          Semantics(
            label: 'DAILY READINESS'.tr(),
            value: '${score.clamp(0, 100).round()}%',
            child: ClipRRect(
              borderRadius: BorderRadius.circular(2.5),
              child: Container(
                height: 5,
                width: double.infinity,
                color: Colors.white.withValues(alpha: 0.06),
                child: FractionallySizedBox(
                  alignment: Alignment.centerLeft,
                  widthFactor: (score / 100.0).clamp(0.0, 1.0),
                  child: Container(
                    decoration: BoxDecoration(
                      color: accent,
                      borderRadius: BorderRadius.circular(2.5),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMetricsGrid(RecoveryCenterSnapshot snapshot) {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _buildMetricTile(
                title: 'Body energy'.tr(),
                value: '${snapshot.safeBodyEnergyScore}',
                unit: '/100',
                progress: snapshot.safeBodyEnergyScore / 100.0,
                accent: _colorBuild,
                icon: Icons.battery_charging_full_rounded,
                status: _energyStatus(snapshot.safeBodyEnergyScore),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildMetricTile(
                title: 'Recovery debt'.tr(),
                value: snapshot.safeRecoveryDebtScore.toStringAsFixed(0),
                unit: '/100',
                progress: snapshot.safeRecoveryDebtScore / 100.0,
                accent: _colorProtect,
                icon: Icons.hourglass_bottom_rounded,
                status: _debtStatus(snapshot.safeRecoveryDebtScore.round()),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _buildMetricTile(
                title: 'Fuel support'.tr(),
                value: '${snapshot.safeFuelScore}',
                unit: '/100',
                progress: snapshot.safeFuelScore / 100.0,
                accent: _colorPress,
                icon: Icons.restaurant_rounded,
                status: _fuelStatus(snapshot.safeFuelScore),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildMetricTile(
                title: 'Load match'.tr(),
                value: '${snapshot.safeLoadScore}',
                unit: '/100',
                progress: snapshot.safeLoadScore / 100.0,
                accent: _colorStabilise,
                icon: Icons.tune_rounded,
                status: _loadStatus(snapshot.safeLoadScore),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildMetricTile({
    required String title,
    required String value,
    required String unit,
    required double progress,
    required Color accent,
    required IconData icon,
    required String status,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _borderColor, width: 0.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Center(child: Icon(icon, size: 15, color: accent)),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 7,
                  vertical: 2.5,
                ),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  status,
                  style: TextStyle(
                    color: accent,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.2,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: _textSecondary,
              fontSize: 12,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.2,
            ),
          ),
          const SizedBox(height: 4),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                value,
                style: const TextStyle(
                  color: _textPrimary,
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.6,
                  fontFeatures: [ui.FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(width: 3),
              Text(
                unit,
                style: const TextStyle(
                  color: _textSecondary,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  fontFeatures: [ui.FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Semantics(
            label: title,
            value: '${(progress.clamp(0.0, 1.0) * 100).round()}%',
            child: ClipRRect(
              borderRadius: BorderRadius.circular(2),
              child: Container(
                height: 4,
                width: double.infinity,
                color: Colors.white.withValues(alpha: 0.06),
                child: FractionallySizedBox(
                  alignment: Alignment.centerLeft,
                  widthFactor: progress.clamp(0.0, 1.0),
                  child: Container(
                    decoration: BoxDecoration(
                      color: accent,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildVitalsRow(RecoveryCenterSnapshot snapshot) {
    return Row(
      children: [
        Expanded(
          child: _buildSystemVitalTile(
            title: 'FUNCTIONAL BIOLOGICAL AGE'.tr(),
            value: snapshot.functionalAgeLabel,
            icon: Icons.auto_awesome_rounded,
            accent: const Color(0xFFBF5AF2),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _buildSystemVitalTile(
            title: 'SIGNAL INTEGRITY'.tr(),
            value: snapshot.signalCoverageLabel,
            icon: Icons.sensors_rounded,
            accent: const Color(0xFF64D2FF),
          ),
        ),
      ],
    );
  }

  Widget _buildSystemVitalTile({
    required String title,
    required String value,
    required IconData icon,
    required Color accent,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _borderColor, width: 0.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 14, color: accent),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: _textSecondary,
                    fontSize: 9.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: _textPrimary,
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.2,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActions(RecoveryCenterSnapshot snapshot) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'ACTIONABLE RECOMMENDATIONS'.tr(),
              style: const TextStyle(
                color: _textSecondary,
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.6,
              ),
            ),
            Text(
              '{count} steps'.trWith({
                'count': '${snapshot.actions.length + 1}',
              }),
              style: const TextStyle(
                color: _textTertiary,
                fontSize: 11,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        SemanticHeading(
          level: 2,
          child: Text(
            'Next best moves'.tr(),
            style: const TextStyle(
              color: _textPrimary,
              fontSize: 20,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.4,
            ),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Specific recommendations for today that directly support recovery.'
              .tr(),
          style: const TextStyle(
            color: _textSecondary,
            fontSize: 13,
            height: 1.35,
          ),
        ),
        const SizedBox(height: 14),
        ...snapshot.actions.map(
          (action) => Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _TouchScale(
              onTap: () => _openAction(action.route),
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: _cardBg,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: _borderColor, width: 0.5),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: action.accent.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Center(
                        child: Icon(
                          action.icon,
                          color: action.accent,
                          size: 19,
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            action.title,
                            style: const TextStyle(
                              color: _textPrimary,
                              fontSize: 14.5,
                              fontWeight: FontWeight.w600,
                              letterSpacing: -0.2,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            action.detail,
                            style: const TextStyle(
                              color: _textSecondary,
                              fontSize: 12.5,
                              height: 1.35,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    const Icon(
                      Icons.chevron_right_rounded,
                      color: _textTertiary,
                      size: 18,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        _TouchScale(
          onTap: _openHealthRecordsVault,
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: _cardBg,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: _borderColor, width: 0.5),
            ),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: const Color(0xFF40C8E0).withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Center(
                    child: Icon(
                      Icons.biotech_rounded,
                      color: Color(0xFF40C8E0),
                      size: 20,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Review health records'.tr(),
                        style: const TextStyle(
                          color: _textPrimary,
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                          letterSpacing: -0.2,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'Open the lab and health vault so recovery decisions can lean on longer-horizon biological context, not only today\'s live device signals.'
                            .tr(),
                        style: const TextStyle(
                          color: _textSecondary,
                          fontSize: 12.5,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                const Icon(
                  Icons.chevron_right_rounded,
                  color: _textTertiary,
                  size: 18,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDeepContext(PerformanceCenterSnapshot performance) {
    final callouts = performance.callouts.take(3).toList(growable: false);
    if (callouts.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'PHYSIOLOGICAL CONTEXT'.tr(),
          style: const TextStyle(
            color: _textSecondary,
            fontSize: 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.6,
          ),
        ),
        const SizedBox(height: 4),
        SemanticHeading(
          level: 2,
          child: Text(
            'Why the center says this'.tr(),
            style: const TextStyle(
              color: _textPrimary,
              fontSize: 20,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.4,
            ),
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          decoration: BoxDecoration(
            color: _cardBg,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: _borderColor, width: 0.5),
          ),
          child: Column(
            children: [
              for (int i = 0; i < callouts.length; i++) ...[
                if (i > 0)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Divider(
                      height: 1,
                      thickness: 0.5,
                      color: Colors.white.withValues(alpha: 0.06),
                    ),
                  ),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      callouts[i].positive
                          ? Icons.check_circle_rounded
                          : Icons.info_outline_rounded,
                      color: callouts[i].positive
                          ? _colorPress
                          : _colorStabilise,
                      size: 17,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            callouts[i].title,
                            style: const TextStyle(
                              color: _textPrimary,
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            callouts[i].body,
                            style: const TextStyle(
                              color: _textSecondary,
                              fontSize: 12.5,
                              height: 1.35,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  void _openAction(RecoveryCenterActionRoute route) {
    switch (route) {
      case RecoveryCenterActionRoute.training:
        Navigator.push(
          context,
          cyraPageRoute(
            routeName: '/training_plan_screen',
            title: 'Training Plan',
            builder: (context) => const TrainingPlanScreen(),
          ),
        );
        break;
      case RecoveryCenterActionRoute.nutrition:
        Navigator.push(
          context,
          cyraPageRoute(
            routeName: '/nutrition_screen',
            title: 'Nutrition',
            builder: (context) => const NutritionScreen(),
          ),
        );
        break;
      case RecoveryCenterActionRoute.sleep:
        Navigator.push(
          context,
          cyraPageRoute(
            routeName: '/sleep_command_center_screen',
            title: 'Sleep Command Center',
            builder: (context) => const SleepCommandCenterScreen(),
          ),
        );
        break;
      case RecoveryCenterActionRoute.signals:
        Navigator.push(
          context,
          cyraPageRoute(
            routeName: '/device_signal_command_screen',
            title: 'Device Signal Command',
            builder: (context) => DeviceSignalCommandScreen(onUpdated: _load),
          ),
        );
        break;
    }
  }

  void _openHealthRecordsVault() {
    Navigator.push(
      context,
      cyraPageRoute(
        routeName: '/health_records_vault_screen',
        title: 'Health Records Vault',
        builder: (context) => HealthRecordsVaultScreen(profile: widget.profile),
      ),
    );
  }

  String _labelHeadline(String label) {
    switch (label.toLowerCase()) {
      case 'press':
        return 'Maximize'.tr();
      case 'build':
        return 'Build load'.tr();
      case 'stabilise':
      case 'stabilize':
        return 'Stabilize'.tr();
      case 'protect':
      default:
        return 'Protect & conserve'.tr();
    }
  }

  String _scoreSubtitle(int score) {
    if (score >= 82) {
      return 'Ready for high training load'.tr();
    }
    if (score >= 68) {
      return 'Controlled training load'.tr();
    }
    if (score >= 55) {
      return 'Focus on technique and hydration'.tr();
    }
    return 'Reduce friction, protect tomorrow'.tr();
  }

  String _readinessBadge(int score) {
    if (score >= 70) return 'Ready'.tr();
    if (score >= 40) return 'Moderate'.tr();
    return 'Protect'.tr();
  }

  String _energyStatus(int score) {
    if (score >= 80) return 'Fully charged'.tr();
    if (score >= 50) return 'Moderate state'.tr();
    if (score >= 25) return 'Low reserve'.tr();
    return 'Depleted'.tr();
  }

  String _debtStatus(int score) {
    if (score <= 15) return 'Minimal debt'.tr();
    if (score <= 45) return 'Manageable'.tr();
    if (score <= 75) return 'Elevated debt'.tr();
    return 'High debt'.tr();
  }

  String _fuelStatus(int score) {
    if (score >= 80) return 'Optimal'.tr();
    if (score >= 55) return 'Sufficient'.tr();
    if (score >= 25) return 'Refuel'.tr();
    return 'Energy deficit'.tr();
  }

  String _loadStatus(int score) {
    if (score >= 75) return 'Optimal'.tr();
    if (score >= 50) return 'Balanced'.tr();
    if (score >= 25) return 'Imbalanced'.tr();
    return 'Mismatch'.tr();
  }

  Color _accent(int score) {
    if (score >= 82) return _colorPress;
    if (score >= 68) return _colorBuild;
    if (score >= 55) return _colorStabilise;
    return _colorProtect;
  }
}

/// Sleek 4-zone Apple Health style segmented spectrum bar
class _RecoverySpectrumBar extends StatelessWidget {
  final int score;

  const _RecoverySpectrumBar({required this.score});

  @override
  Widget build(BuildContext context) {
    final activeIndex = _tierIndex(score);

    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _segment(
                color: const Color(0xFFFF453A),
                isActive: activeIndex == 0,
              ),
            ),
            const SizedBox(width: 4),
            Expanded(
              child: _segment(
                color: const Color(0xFFFF9F0A),
                isActive: activeIndex == 1,
              ),
            ),
            const SizedBox(width: 4),
            Expanded(
              child: _segment(
                color: const Color(0xFF64D2FF),
                isActive: activeIndex == 2,
              ),
            ),
            const SizedBox(width: 4),
            Expanded(
              child: _segment(
                color: const Color(0xFF30D158),
                isActive: activeIndex == 3,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            _tierLabel(
              'Protect (0-54)',
              activeIndex == 0,
              const Color(0xFFFF453A),
            ),
            _tierLabel(
              'Stabilise (55-67)',
              activeIndex == 1,
              const Color(0xFFFF9F0A),
            ),
            _tierLabel(
              'Build (68-81)',
              activeIndex == 2,
              const Color(0xFF64D2FF),
            ),
            _tierLabel(
              'Press (82-100)',
              activeIndex == 3,
              const Color(0xFF30D158),
            ),
          ],
        ),
      ],
    );
  }

  Widget _segment({required Color color, required bool isActive}) {
    return Container(
      height: 4.5,
      decoration: BoxDecoration(
        color: isActive ? color : color.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(2.5),
      ),
    );
  }

  Widget _tierLabel(String text, bool isActive, Color color) {
    return Text(
      text,
      style: TextStyle(
        color: isActive ? color : const Color(0xFF636366),
        fontSize: 9.5,
        fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
      ),
    );
  }

  int _tierIndex(int score) {
    if (score >= 82) return 3;
    if (score >= 68) return 2;
    if (score >= 55) return 1;
    return 0;
  }
}

/// Emil Kowalski Tactile Touch Feedback Wrapper
class _TouchScale extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;

  const _TouchScale({required this.child, this.onTap});

  @override
  State<_TouchScale> createState() => _TouchScaleState();
}

class _TouchScaleState extends State<_TouchScale> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return CyraFocusableTap(
      onTapDown: (_) {
        setState(() => _pressed = true);
        HapticFeedback.lightImpact();
      },
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      onTap: widget.onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedScale(
        scale: _pressed ? 0.97 : 1.0,
        duration: const Duration(milliseconds: 140),
        curve: Curves.easeOutCubic,
        child: widget.child,
      ),
    );
  }
}
