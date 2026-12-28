import 'dart:ui' as ui;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import '../../widgets/cyra/cyra_focusable_tap.dart';
import '../../widgets/cyra/cyra_refresh_scope.dart';
import 'package:intl/intl.dart';

import '../../models/performance_center_snapshot.dart';
import '../../models/user_profile.dart';
import '../../models/wellness_snapshot.dart';
import '../../services/performance/performance_center_service.dart';
import '../../services/analytics/performance_lab_service.dart';
import '../../services/preferences/unit_preferences_service.dart';
import '../../services/haptic_service.dart';
import '../../widgets/common/accessible_chart_scope.dart';
import '../../widgets/space_command_surfaces.dart';
import '../../localization/app_strings.dart';
import '../../theme/app_typography.dart';
import '../../utils/formatters.dart';
import '../../theme/sovereign_design_system.dart';

class PerformanceLabScreen extends StatefulWidget {
  const PerformanceLabScreen({
    super.key,
    required this.profile,
    required this.onOpenRecovery,
    required this.onOpenSleep,
    required this.onOpenCycle,
    required this.onOpenSources,
    required this.onOpenTraining,
    required this.onOpenNutrition,
    required this.onOpenGlucose,
    required this.onOpenHabits,
    required this.onOpenChallenges,
    required this.onOpenCommunity,
    required this.onOpenReviewInbox,
    required this.onOpenResources,
    required this.onOpenPlanExport,
    required this.onOpenHealthRecords,
    required this.onOpenCoachWeek,
    required this.onOpenCreatorMode,
  });

  final UserProfile profile;
  final VoidCallback onOpenRecovery;
  final VoidCallback onOpenSleep;
  final VoidCallback onOpenCycle;
  final VoidCallback onOpenSources;
  final VoidCallback onOpenTraining;
  final VoidCallback onOpenNutrition;
  final VoidCallback onOpenGlucose;
  final VoidCallback onOpenHabits;
  final VoidCallback onOpenChallenges;
  final VoidCallback onOpenCommunity;
  final VoidCallback onOpenReviewInbox;
  final VoidCallback onOpenResources;
  final VoidCallback onOpenPlanExport;
  final VoidCallback onOpenHealthRecords;
  final VoidCallback onOpenCoachWeek;
  final VoidCallback onOpenCreatorMode;

  @override
  State<PerformanceLabScreen> createState() => _PerformanceLabScreenState();
}

class _PerformanceLabScreenState extends State<PerformanceLabScreen> {
  final PerformanceCenterService _service = PerformanceCenterService();

  PerformanceCenterSnapshot? _snapshot;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool forceRefresh = false}) async {
    setState(() => _isLoading = true);
    final snapshot = await _service.build(
      profile: widget.profile,
      forceRefresh: forceRefresh,
    );
    if (!mounted) {
      return;
    }
    setState(() {
      _snapshot = snapshot;
      _isLoading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final snapshot = _snapshot;
    final palette = _paletteFor(snapshot?.edgeScore ?? 0);

    return CyraRefreshScope(
      onRefresh: () => _load(forceRefresh: true),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SpaceCommandScaffold(
          accent: palette.accent,
          child: SafeArea(
            child: _isLoading
                ? Center(
                    child: Semantics(
                      liveRegion: true,
                      child: CircularProgressIndicator(
                        semanticsLabel: 'Loading'.tr(),
                      ),
                    ),
                  )
                : RefreshIndicator(
                    onRefresh: () => _load(forceRefresh: true),
                    color: palette.accent,
                    child: ListView(
                      physics: const BouncingScrollPhysics(
                        parent: AlwaysScrollableScrollPhysics(),
                      ),
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
                      children: [
                        _buildTopBar(palette),
                        const SizedBox(height: 16),
                        if (snapshot != null) ...[
                          _buildHero(snapshot, palette),
                          const SizedBox(height: 18),
                          _buildCoachActions(snapshot, palette),
                          const SizedBox(height: 18),
                          _buildQuickActions(snapshot, palette),
                          const SizedBox(height: 18),
                          _buildTriad(snapshot, palette),
                          const SizedBox(height: 18),
                          _buildSleepAndLoad(snapshot, palette),
                          const SizedBox(height: 18),
                          _buildVdotAndPredictions(snapshot, palette),
                          const SizedBox(height: 18),
                          _buildDecisionStack(snapshot, palette),
                          const SizedBox(height: 18),
                          _buildJournalPulse(snapshot, palette),
                          const SizedBox(height: 18),
                          _buildSourceTrust(snapshot, palette),
                        ],
                      ],
                    ),
                  ),
          ),
        ),
      ),
    );
  }

  Widget _buildTopBar(_LabPalette palette) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 420;
        final backButton = Semantics(
          button: true,
          container: true,
          label: 'Back'.tr(context),
          onTap: () {
            HapticService.selection();
            Navigator.of(context).pop();
          },
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () {
                HapticService.selection();
                Navigator.of(context).pop();
              },
              borderRadius: BorderRadius.circular(16),
              child: ExcludeSemantics(
                child: Ink(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1C1C1E),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.08),
                      width: 0.5,
                    ),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.arrow_back_ios_new_rounded,
                        color: Colors.white,
                        size: 15,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );

        final sourcesButton = CyraFocusableTap(
          useMaterialInk: true,
          onTap: () {
            HapticService.selection();
            widget.onOpenSources();
          },
          borderRadius: BorderRadius.circular(16),
          child: Ink(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xFF1C1C1E),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.08),
                width: 0.5,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.tune_rounded, color: Colors.white, size: 15),
                const SizedBox(width: 6),
                Text(
                  'Sources'.tr(),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        );

        if (compact) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  backButton,
                  const Spacer(),
                  CyraRefreshButton(
                    onRefresh: () => _load(forceRefresh: true),
                    iconColor: Colors.white,
                    backgroundColor: Colors.white.withValues(alpha: 0.12),
                    visualSize: 36,
                  ),
                  const SizedBox(width: 8),
                  sourcesButton,
                ],
              ),
              const SizedBox(height: 16),
              Semantics(
                header: true,
                headingLevel: 1,
                child: Text(
                  'Performance Lab'.tr(),
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 26,
                    letterSpacing: -0.5,
                  ),
                ),
              ),
            ],
          );
        }

        return Row(
          children: [
            backButton,
            const Spacer(),
            Semantics(
              header: true,
              headingLevel: 2,
              child: Text(
                'Performance Lab'.tr(),
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                  fontSize: 18,
                  letterSpacing: -0.2,
                ),
              ),
            ),
            const Spacer(),
            CyraRefreshButton(
              onRefresh: () => _load(forceRefresh: true),
              iconColor: Colors.white,
              backgroundColor: Colors.white.withValues(alpha: 0.12),
              visualSize: 36,
            ),
            const SizedBox(width: 8),
            sourcesButton,
          ],
        );
      },
    );
  }

  Widget _buildHero(PerformanceCenterSnapshot snapshot, _LabPalette palette) {
    final age = snapshot.functionalAgeInsight;
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: const Color(0xFF1C1C1E),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.06),
          width: 0.5,
        ),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth < 620;
          final body = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'PERFORMANCE READINESS'.tr(),
                style: TextStyle(
                  color: palette.accent,
                  fontWeight: FontWeight.w600,
                  fontSize: 11,
                  letterSpacing: 0.8,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Athletic Performance Overview'.tr(),
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                  fontSize: compact ? 20 : 22,
                  height: 1.15,
                  letterSpacing: -0.3,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                snapshot.edgeSummary,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Colors.white.withValues(alpha: 0.70),
                  height: 1.5,
                  fontSize: compact ? 13 : 14,
                ),
              ),
              const SizedBox(height: 20),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  _infoChip(
                    icon: Icons.bolt_rounded,
                    title: 'Body energy',
                    value: '${snapshot.bodyEnergy}',
                  ),
                  _infoChip(
                    icon: Icons.device_hub_rounded,
                    title: 'Connected sources',
                    value: '${snapshot.connectedSources}',
                  ),
                  if (age != null)
                    _infoChip(
                      icon: Icons.timelapse_rounded,
                      title: 'Functional age',
                      value: age.functionalAge.toStringAsFixed(1),
                    ),
                ],
              ),
            ],
          );

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (compact)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    body,
                    const SizedBox(height: 24),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [_buildScoreOrb(snapshot, palette, size: 84)],
                    ),
                  ],
                )
              else
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: body),
                    const SizedBox(width: 32),
                    Column(
                      children: [_buildScoreOrb(snapshot, palette, size: 88)],
                    ),
                  ],
                ),
              const SizedBox(height: 24),
              const Divider(color: Colors.white10, height: 1),
              const SizedBox(height: 20),
              Text(
                'RECOVERY TREND'.tr(),
                style: TextStyle(
                  color: SovereignColors.textMuted,
                  fontWeight: FontWeight.w700,
                  fontSize: 10,
                  letterSpacing: 0.8,
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                height: 200,
                child: _buildReadinessChart(snapshot.wellnessSnapshot, palette),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildCoachActions(
    PerformanceCenterSnapshot snapshot,
    _LabPalette palette,
  ) {
    final readiness = snapshot.wellnessSnapshot.readinessScore;
    final fuelScore = snapshot.fuelScore;
    final confidence = snapshot.wellnessSnapshot.confidence.score;
    final primary = readiness < 65
        ? (
            title: 'Protect recovery first',
            detail:
                'Readiness is the limiting signal today, so the smartest move is to bias toward recovery, sleep, and lower-friction execution.',
            icon: Icons.favorite_rounded,
            color: const Color(0xFFF97316),
            onTap: widget.onOpenRecovery,
          )
        : fuelScore < 68
        ? (
            title: 'Close the fuel gap',
            detail:
                'Fuel support is lagging behind the rest of the system. Clean up nutrition before asking for more output.',
            icon: Icons.restaurant_rounded,
            color: const Color(0xFF22C55E),
            onTap: widget.onOpenNutrition,
          )
        : confidence < 70
        ? (
            title: 'Improve signal trust',
            detail:
                'The body may be ready, but the data stack is still thin. Improve device and source confidence before overreacting to one score.',
            icon: Icons.link_rounded,
            color: const Color(0xFF38BDF8),
            onTap: widget.onOpenSources,
          )
        : (
            title: 'Press the next performance edge',
            detail:
                'Recovery, fuel, and confidence are all in a workable lane. The right move now is to turn stability into planned execution.',
            icon: Icons.trending_up_rounded,
            color: palette.accent,
            onTap: widget.onOpenTraining,
          );

    final supporting =
        <
          ({
            String title,
            String subtitle,
            IconData icon,
            Color color,
            VoidCallback onTap,
          })
        >[
          (
            title: 'Sleep',
            subtitle: snapshot.wellnessSnapshot.sleepCoach.title,
            icon: Icons.bedtime_rounded,
            color: const Color(0xFF06B6D4),
            onTap: widget.onOpenSleep,
          ),
          (
            title: 'Review inbox',
            subtitle: 'Turn insight into follow-through',
            icon: Icons.fact_check_rounded,
            color: const Color(0xFF10B981),
            onTap: widget.onOpenReviewInbox,
          ),
          (
            title: 'Community',
            subtitle: 'Use accountability as pressure support',
            icon: Icons.groups_2_rounded,
            color: const Color(0xFF3B82F6),
            onTap: widget.onOpenCommunity,
          ),
          (
            title: 'Coach Week',
            subtitle:
                'Move from today logic into the full weekly orchestration.',
            icon: Icons.view_week_rounded,
            color: const Color(0xFF8B5CF6),
            onTap: widget.onOpenCoachWeek,
          ),
          (
            title: 'Export plan',
            subtitle:
                'Translate the current command state into something shareable.',
            icon: Icons.ios_share_rounded,
            color: const Color(0xFFFB7185),
            onTap: widget.onOpenPlanExport,
          ),
          (
            title: 'Creator mode',
            subtitle:
                'Turn today command logic into shareable cards and widgets.',
            icon: Icons.auto_awesome_rounded,
            color: const Color(0xFFF97316),
            onTap: widget.onOpenCreatorMode,
          ),
        ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle(
          title: 'Coach actions',
          subtitle:
              'A stronger command center does not only explain the state. It tells you which move deserves action first.',
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: const Color(0xFF1C1C1E),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.06),
              width: 0.5,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: primary.color.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(primary.icon, color: primary.color, size: 22),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          primary.title,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.2,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          primary.detail,
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.70),
                            fontSize: 13,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: FilledButton.tonal(
                  onPressed: () {
                    HapticService.selection();
                    primary.onTap();
                  },
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF2C2C2E),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(primary.icon, size: 16),
                      const SizedBox(width: 8),
                      Text(
                        primary.title.tr(),
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(width: 4),
                      const Icon(Icons.chevron_right_rounded, size: 16),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: supporting
              .map(
                (action) => SizedBox(
                  width: 220,
                  child: _actionTile(
                    icon: action.icon,
                    title: action.title,
                    subtitle: action.subtitle,
                    color: action.color,
                    onTap: action.onTap,
                  ),
                ),
              )
              .toList(growable: false),
        ),
      ],
    );
  }

  Widget _buildQuickActions(
    PerformanceCenterSnapshot snapshot,
    _LabPalette palette,
  ) {
    final isFemale = widget.profile.gender == AthleteGender.female;
    final actions =
        <
          ({
            IconData icon,
            String title,
            String subtitle,
            Color color,
            VoidCallback onTap,
          })
        >[
          (
            icon: Icons.health_and_safety_rounded,
            title: 'Deep Recovery',
            subtitle: 'Open the full recovery dashboard',
            color: const Color(0xFF38BDF8),
            onTap: widget.onOpenRecovery,
          ),
          (
            icon: Icons.bedtime_rounded,
            title: 'Sleep Command',
            subtitle: 'Bedtime, wake window, and next-day protection',
            color: const Color(0xFF06B6D4),
            onTap: widget.onOpenSleep,
          ),
          if (isFemale)
            (
              icon: Icons.favorite_border_rounded,
              title: 'Cycle Command',
              subtitle: 'Phase-aware recovery, stability, and training lens',
              color: const Color(0xFFEC4899),
              onTap: widget.onOpenCycle,
            ),
          (
            icon: Icons.fitness_center_rounded,
            title: 'Training Command',
            subtitle:
                'Target ${snapshot.wellnessSnapshot.strainTarget.target.toStringAsFixed(0)} load points today',
            color: const Color(0xFF22C55E),
            onTap: widget.onOpenTraining,
          ),
          (
            icon: Icons.restaurant_menu_rounded,
            title: 'Fuel Command',
            subtitle: 'Fuel readiness ${snapshot.fuelScore}/100',
            color: const Color(0xFFF59E0B),
            onTap: widget.onOpenNutrition,
          ),
          (
            icon: Icons.monitor_heart_rounded,
            title: 'Glucose Command',
            subtitle: 'Meal stability, spot checks, and crash-risk decoding',
            color: const Color(0xFF14B8A6),
            onTap: widget.onOpenGlucose,
          ),
          (
            icon: Icons.link_rounded,
            title: 'Signal Trust',
            subtitle:
                '${snapshot.wellnessSnapshot.confidence.score}/100 confidence with source control',
            color: palette.accent,
            onTap: widget.onOpenSources,
          ),
          (
            icon: Icons.checklist_rounded,
            title: 'Habits Command',
            subtitle: 'Daily habits, streaks, and self check-ins',
            color: const Color(0xFFA855F7),
            onTap: widget.onOpenHabits,
          ),
          (
            icon: Icons.workspace_premium_rounded,
            title: 'Challenge Center',
            subtitle: 'Momentum, unlock lanes, and active missions',
            color: const Color(0xFFEAB308),
            onTap: widget.onOpenChallenges,
          ),
          (
            icon: Icons.groups_2_rounded,
            title: 'Community Command',
            subtitle: 'Accountability inbox, squads, and momentum feed',
            color: const Color(0xFF3B82F6),
            onTap: widget.onOpenCommunity,
          ),
          (
            icon: Icons.fact_check_rounded,
            title: 'Review Inbox',
            subtitle: 'Questionnaires, priority scoring, and follow-through',
            color: const Color(0xFF10B981),
            onTap: widget.onOpenReviewInbox,
          ),
          (
            icon: Icons.video_library_rounded,
            title: 'Resource Vault',
            subtitle: 'Open-now content, smart collections, and memory',
            color: const Color(0xFF6366F1),
            onTap: widget.onOpenResources,
          ),
          (
            icon: Icons.ios_share_rounded,
            title: 'Plan Export',
            subtitle: 'Turn command logic into a client-ready plan',
            color: const Color(0xFFFB7185),
            onTap: widget.onOpenPlanExport,
          ),
          (
            icon: Icons.view_week_rounded,
            title: 'Coach Week',
            subtitle: 'Escalate today signals into a weekly operating rhythm',
            color: const Color(0xFF8B5CF6),
            onTap: widget.onOpenCoachWeek,
          ),
          (
            icon: Icons.biotech_rounded,
            title: 'Health Records Vault',
            subtitle: 'Biomarkers, lab confidence, and biology context',
            color: const Color(0xFF14B8A6),
            onTap: widget.onOpenHealthRecords,
          ),
          (
            icon: Icons.auto_awesome_rounded,
            title: 'Creator Mode',
            subtitle: 'Export the strongest story, not just the raw data',
            color: const Color(0xFFF97316),
            onTap: widget.onOpenCreatorMode,
          ),
        ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 760
            ? 3
            : constraints.maxWidth >= 500
            ? 2
            : 1;
        final width = (constraints.maxWidth - 12 * (columns - 1)) / columns;
        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: actions
              .map(
                (action) => SizedBox(
                  width: width,
                  child: _actionTile(
                    icon: action.icon,
                    title: action.title,
                    subtitle: action.subtitle,
                    color: action.color,
                    onTap: action.onTap,
                  ),
                ),
              )
              .toList(growable: false),
        );
      },
    );
  }

  Widget _buildTriad(PerformanceCenterSnapshot snapshot, _LabPalette palette) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle(
          title: 'The performance triad',
          subtitle:
              'Recovery, load, and fuel in one line of sight, so no single metric can trick you.',
        ),
        const SizedBox(height: 12),
        ...snapshot.metrics.map(
          (metric) => Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _metricPanel(metric: metric, palette: palette),
          ),
        ),
      ],
    );
  }

  Widget _buildSleepAndLoad(
    PerformanceCenterSnapshot snapshot,
    _LabPalette palette,
  ) {
    final need = snapshot.wellnessSnapshot.sleepNeed;
    final strain = snapshot.wellnessSnapshot.strainTarget;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle(
          title: 'Sleep and load orchestration',
          subtitle:
              'This layer turns readiness into bedtime, training ceiling, and execution boundaries.',
        ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, constraints) {
            final stacked = constraints.maxWidth < 620;
            final left = _largeStatCard(
              title: 'Tonight\'s sleep target',
              value: _formatMinutes(need.recommendedMinutes),
              detail:
                  '${need.label} • debt ${need.debtAdjustmentMinutes >= 0 ? '+' : ''}${need.debtAdjustmentMinutes} min',
              footer: need.summary,
              accent: const Color(0xFF38BDF8),
            );
            final right = _largeStatCard(
              title: 'Readiness-based strain',
              value: strain.target.toStringAsFixed(0),
              detail:
                  'Optimal ${strain.optimalLow.toStringAsFixed(0)}-${strain.optimalHigh.toStringAsFixed(0)}',
              footer:
                  'Today load ${snapshot.todaysTrainingLoad.toStringAsFixed(0)} • alignment ${snapshot.loadAlignment}/100',
              accent: const Color(0xFF22C55E),
            );

            if (stacked) {
              return Column(
                children: [left, const SizedBox(height: 12), right],
              );
            }

            return Row(
              children: [
                Expanded(child: left),
                const SizedBox(width: 12),
                Expanded(child: right),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _buildDecisionStack(
    PerformanceCenterSnapshot snapshot,
    _LabPalette palette,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle(
          title: 'Decision stack',
          subtitle:
              'Why this is stronger than a normal dashboard: it combines confidence, alerts, journal context, and under-fuelling risk before asking for action.',
        ),
        const SizedBox(height: 12),
        ...snapshot.callouts.map(
          (callout) => Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFF1C1C1E),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.06),
                width: 0.5,
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color:
                        (callout.positive
                                ? const Color(0xFF22C55E)
                                : const Color(0xFFF97316))
                            .withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    callout.positive
                        ? Icons.north_east_rounded
                        : Icons.shield_moon_rounded,
                    color: callout.positive
                        ? const Color(0xFF22C55E)
                        : const Color(0xFFF97316),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        callout.title,
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        callout.body,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Colors.white.withValues(alpha: 0.70),
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildJournalPulse(
    PerformanceCenterSnapshot snapshot,
    _LabPalette palette,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle(
          title: 'Journal pulse',
          subtitle:
              'Context belongs next to the score. Travel, stress, alcohol, or late meals should never be hidden in another tab.',
        ),
        const SizedBox(height: 12),
        if (snapshot.journalPulses.isEmpty)
          _emptyPanel(
            'No journal tags yet',
            'Open Deep Recovery and annotate a day. Once you add context, this panel starts showing which real-life behaviours moved your readiness.',
          )
        else
          LayoutBuilder(
            builder: (context, constraints) {
              Widget buildPulseCard(dynamic pulse, {required bool stacked}) {
                return Container(
                  width: stacked ? double.infinity : 232,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    color: const Color(0xFF1C1C1E),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.06),
                      width: 0.5,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            DateFormat('EEE d MMM').format(pulse.date),
                            style: Theme.of(context).textTheme.titleSmall
                                ?.copyWith(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                ),
                          ),
                          const Spacer(),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: _scoreColor(
                                pulse.readinessScore,
                              ).withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: pulse.readinessScore > 0
                                ? Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        pulse.readinessScore >= 75
                                            ? Icons.trending_up_rounded
                                            : pulse.readinessScore >= 55
                                            ? Icons.trending_flat_rounded
                                            : Icons.trending_down_rounded,
                                        size: 13,
                                        color: _scoreColor(
                                          pulse.readinessScore,
                                        ),
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        '${pulse.readinessScore} · ${pulse.readinessScore >= 75
                                            ? 'OK'
                                            : pulse.readinessScore >= 55
                                            ? 'MID'
                                            : 'LOW'}',
                                        style: TextStyle(
                                          color: _scoreColor(
                                            pulse.readinessScore,
                                          ),
                                          fontWeight: FontWeight.w800,
                                          fontFeatures: const <ui.FontFeature>[
                                            ui.FontFeature.tabularFigures(),
                                          ],
                                        ),
                                      ),
                                    ],
                                  )
                                : Text(
                                    'No score'.tr(),
                                    style: TextStyle(
                                      color: _scoreColor(pulse.readinessScore),
                                      fontWeight: FontWeight.w800,
                                      fontFeatures: const <ui.FontFeature>[
                                        ui.FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: pulse.tags
                            .map<Widget>(
                              (tag) => Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: palette.accent.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  tag,
                                  style: TextStyle(
                                    color: palette.accent,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            )
                            .toList(),
                      ),
                      if (stacked)
                        const SizedBox(height: 12)
                      else
                        const Spacer(),
                      Text(
                        pulse.note.trim().isEmpty
                            ? 'Tagged context only'
                            : pulse.note,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Colors.white.withValues(alpha: 0.74),
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                );
              }

              if (constraints.maxWidth < 360) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var i = 0; i < snapshot.journalPulses.length; i++) ...[
                      if (i > 0) const SizedBox(height: 12),
                      buildPulseCard(snapshot.journalPulses[i], stacked: true),
                    ],
                  ],
                );
              }
              return SizedBox(
                height: 170,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: snapshot.journalPulses.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 12),
                  itemBuilder: (context, index) => buildPulseCard(
                    snapshot.journalPulses[index],
                    stacked: false,
                  ),
                ),
              );
            },
          ),
      ],
    );
  }

  Widget _buildSourceTrust(
    PerformanceCenterSnapshot snapshot,
    _LabPalette palette,
  ) {
    final confidence = snapshot.wellnessSnapshot.confidence;
    final age = snapshot.functionalAgeInsight;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle(
          title: 'Source trust and longevity',
          subtitle:
              'Scores become more useful when you can see what data they are standing on and how that affects long-term health.',
        ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, constraints) {
            final stacked = constraints.maxWidth < 620;
            final left = _largeStatCard(
              title: 'Signal confidence',
              value: '${confidence.score}',
              detail: confidence.label,
              footer: confidence.summary,
              accent: palette.accent,
            );
            final right = _largeStatCard(
              title: 'Pace of aging',
              value: age == null ? '--' : age.paceOfAging.toStringAsFixed(2),
              detail: age?.paceLabel ?? 'Waiting for more data',
              footer:
                  age?.summary ??
                  'Connect more sources to activate a stronger long-range health narrative.',
              accent: const Color(0xFFA855F7),
            );

            if (stacked) {
              return Column(
                children: [left, const SizedBox(height: 12), right],
              );
            }

            return Row(
              children: [
                Expanded(child: left),
                const SizedBox(width: 12),
                Expanded(child: right),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _buildScoreOrb(
    PerformanceCenterSnapshot snapshot,
    _LabPalette palette, {
    double size = 130,
  }) {
    return SpaceHeroOrb(
      score: snapshot.edgeScore,
      label: snapshot.edgeLabel,
      accent: palette.accent,
      size: size,
    );
  }

  Widget _buildReadinessChart(WellnessSnapshot snapshot, _LabPalette palette) {
    final data = snapshot.dailySummaries.take(10).toList().reversed.toList();
    if (data.isEmpty) {
      return _emptyPanel(
        'No chart data yet',
        'Connect health data and train for a few days to activate the recovery trend line.',
      );
    }

    final latestReadiness = data.last.readinessScore;
    return AccessibleChartScope(
      label:
          'Recovery readiness trend line chart, ${data.length} days, latest score $latestReadiness out of 100',
      itemCount: data.length,
      showActiveReadout: true,
      valueBuilder: (index) {
        final d = data[index];
        return '${DateFormat('E d MMM').format(d.date)}: ${d.readinessScore}/100';
      },
      child: LineChart(
        LineChartData(
          minY: 0,
          maxY: 100,
          gridData: FlGridData(
            show: true,
            drawVerticalLine: false,
            horizontalInterval: 25,
            getDrawingHorizontalLine: (value) => FlLine(
              color: Colors.white.withValues(alpha: 0.05),
              strokeWidth: 1,
            ),
          ),
          titlesData: FlTitlesData(
            topTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
            rightTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 32,
                interval: 25,
                getTitlesWidget: (value, _) => Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Text(
                    value.toInt().toString(),
                    style: TextStyle(
                      color: SovereignColors.textTertiary,
                      fontSize: 9,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 28,
                interval: data.length <= 4
                    ? 1
                    : data.length <= 8
                    ? 2
                    : 3,
                getTitlesWidget: (value, _) {
                  final index = value.toInt();
                  if (index < 0 || index >= data.length) {
                    return const SizedBox.shrink();
                  }
                  return Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      DateFormat('E').format(data[index].date).toUpperCase(),
                      style: TextStyle(
                        color: SovereignColors.textTertiary,
                        fontSize: 10,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
          borderData: FlBorderData(show: false),
          lineBarsData: [
            LineChartBarData(
              spots: List<FlSpot>.generate(
                data.length,
                (index) => FlSpot(
                  index.toDouble(),
                  data[index].readinessScore.toDouble(),
                ),
              ),
              isCurved: data.length > 1,
              curveSmoothness: 0.4,
              barWidth: 4,
              gradient: LinearGradient(
                colors: <Color>[palette.accent, const Color(0xFF38BDF8)],
              ),
              dotData: FlDotData(
                show: true,
                getDotPainter: (spot, percent, barData, index) =>
                    FlDotCirclePainter(
                      radius: 4,
                      color: palette.accent,
                      strokeWidth: 2,
                      strokeColor: Colors.white,
                    ),
              ),
              belowBarData: BarAreaData(
                show: true,
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: <Color>[
                    palette.accent.withValues(alpha: 0.20),
                    palette.accent.withValues(alpha: 0.0),
                  ],
                ),
              ),
            ),
          ],
          rangeAnnotations: RangeAnnotations(
            horizontalRangeAnnotations: [
              HorizontalRangeAnnotation(
                y1: snapshot.strainTarget.optimalLow * 0.8,
                y2: snapshot.strainTarget.optimalHigh * 0.95,
                color: const Color(0xFF22C55E).withValues(alpha: 0.04),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _metricPanel({
    required PerformanceCenterMetric metric,
    required _LabPalette palette,
  }) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFF1C1C1E),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.06),
          width: 0.5,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  metric.label.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.5),
                    fontWeight: FontWeight.w700,
                    fontSize: 11,
                    letterSpacing: 1.0,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: palette.accent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  metric.status,
                  style: TextStyle(
                    color: palette.accent,
                    fontWeight: FontWeight.w700,
                    fontSize: 10,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                metric.value,
                style: AppType.metricLarge(color: Colors.white).copyWith(
                  fontFeatures: const <ui.FontFeature>[
                    ui.FontFeature.tabularFigures(),
                  ],
                ),
              ),
              if (metric.unit.isNotEmpty) ...[
                const SizedBox(width: 4),
                Text(
                  metric.unit,
                  style: TextStyle(
                    color: SovereignColors.textMuted,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 16),
          Semantics(
            label: metric.label,
            value: '${(metric.progress.clamp(0.0, 1.0) * 100).round()}%',
            child: Stack(
              children: [
                Container(
                  height: 4,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                FractionallySizedBox(
                  widthFactor: metric.progress.clamp(0.0, 1.0),
                  child: Container(
                    height: 4,
                    decoration: BoxDecoration(
                      color: palette.accent,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Text(
            metric.summary,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Colors.white.withValues(alpha: 0.65),
              height: 1.45,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }

  Widget _largeStatCard({
    required String title,
    required String value,
    required String detail,
    required String footer,
    required Color accent,
  }) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFF1C1C1E),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.06),
          width: 0.5,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title.toUpperCase(),
            style: TextStyle(
              color: SovereignColors.textSecondary,
              fontWeight: FontWeight.w700,
              fontSize: 10,
              letterSpacing: 1.0,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 28,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
              fontFeatures: <ui.FontFeature>[ui.FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 4),
          Text(
            detail,
            style: TextStyle(
              color: accent,
              fontWeight: FontWeight.w700,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 16),
          const Divider(color: Colors.white10, height: 1),
          const SizedBox(height: 16),
          Text(
            footer,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Colors.white.withValues(alpha: 0.6),
              height: 1.45,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  Widget _actionTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color color,
    required VoidCallback onTap,
  }) {
    return CyraFocusableTap(
      useMaterialInk: true,
      expand: true,
      onTap: () {
        HapticService.selection();
        onTap();
      },
      borderRadius: BorderRadius.circular(18),
      child: Ink(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          color: const Color(0xFF1C1C1E),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.06),
            width: 0.5,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: color, size: 20),
            ),
            const SizedBox(height: 14),
            Text(
              title.tr(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.w700,
                fontSize: 14,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              subtitle.tr(),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Colors.white.withValues(alpha: 0.6),
                height: 1.3,
                fontSize: 11,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _emptyPanel(String title, String body) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        color: const Color(0xFF1C1C1E),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.06),
          width: 0.5,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            body,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Colors.white.withValues(alpha: 0.70),
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionTitle({required String title, required String subtitle}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          headingLevel: 2,
          child: Text(
            title.tr(),
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          subtitle.tr(),
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            color: Colors.white.withValues(alpha: 0.68),
            height: 1.45,
          ),
        ),
      ],
    );
  }

  Widget _infoChip({
    required IconData icon,
    required String title,
    required String value,
  }) {
    return SpaceInfoChip(
      icon: icon,
      label: '${title.tr()} · $value',
      accent: _chipAccent(title),
    );
  }

  Color _chipAccent(String title) {
    if (title.contains('Body')) return const Color(0xFF38BDF8);
    if (title.contains('Connected')) return const Color(0xFF22C55E);
    return const Color(0xFFF59E0B);
  }

  String _formatMinutes(int minutes) {
    final hours = minutes ~/ 60;
    final remainder = minutes % 60;
    return '${hours}h ${remainder.toString().padLeft(2, '0')}m';
  }

  Color _scoreColor(int score) {
    if (score >= 80) {
      return const Color(0xFF22C55E);
    }
    if (score >= 60) {
      return const Color(0xFFF59E0B);
    }
    return const Color(0xFFEF4444);
  }

  _LabPalette _paletteFor(int score) {
    if (score >= 80) {
      return const _LabPalette(
        accent: Color(0xFF30D158),
        top: Color(0xFF000000),
        panel: Color(0xFF1C1C1E),
      );
    }
    if (score >= 60) {
      return const _LabPalette(
        accent: Color(0xFFFF9F0A),
        top: Color(0xFF000000),
        panel: Color(0xFF1C1C1E),
      );
    }
    return const _LabPalette(
      accent: Color(0xFF0A84FF),
      top: Color(0xFF000000),
      panel: Color(0xFF1C1C1E),
    );
  }

  Widget _buildVdotAndPredictions(
    PerformanceCenterSnapshot snapshot,
    _LabPalette palette,
  ) {
    double baselineDistance = 5000.0;
    Duration baselineTime = const Duration(minutes: 22, seconds: 30);

    final rec5k =
        widget.profile.getRecordFor('5000m') ??
        widget.profile.getRecordFor('5K');
    final rec10k =
        widget.profile.getRecordFor('10000m') ??
        widget.profile.getRecordFor('10K');
    final rec1500m = widget.profile.getRecordFor('1500m');

    if (rec5k != null && rec5k.current != null) {
      final parsed = PerformanceLabService.instance.parsePerformance(
        rec5k.current!.performance,
      );
      if (parsed != null) {
        baselineDistance = 5000.0;
        baselineTime = parsed;
      }
    } else if (rec10k != null && rec10k.current != null) {
      final parsed = PerformanceLabService.instance.parsePerformance(
        rec10k.current!.performance,
      );
      if (parsed != null) {
        baselineDistance = 10000.0;
        baselineTime = parsed;
      }
    } else if (rec1500m != null && rec1500m.current != null) {
      final parsed = PerformanceLabService.instance.parsePerformance(
        rec1500m.current!.performance,
      );
      if (parsed != null) {
        baselineDistance = 1500.0;
        baselineTime = parsed;
      }
    }

    final double vdot = PerformanceLabService.instance.calculateVDOT(
      baselineDistance,
      baselineTime,
    );
    final projections = PerformanceLabService.instance.getProjections(
      widget.profile,
    );

    String vdotLabel = 'Excellent';
    if (vdot < 35) {
      vdotLabel = 'Beginner';
    } else if (vdot < 45) {
      vdotLabel = 'Developing';
    } else if (vdot < 55) {
      vdotLabel = 'Advanced';
    } else if (vdot < 65) {
      vdotLabel = 'Elite';
    } else {
      vdotLabel = 'Champion';
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle(
          title: 'Performance Predictions & VDOT',
          subtitle:
              'Jack Daniels VDOT aerobic score and Riegel race projections based on your active personal records.',
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: const Color(0xFF1C1C1E),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.06),
              width: 0.5,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(
                      color: const Color(0xFF8B5CF6).withValues(alpha: 0.14),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: const Color(0xFF8B5CF6).withValues(alpha: 0.28),
                        width: 1,
                      ),
                    ),
                    child: Center(
                      child: Text(
                        vdot.toStringAsFixed(1),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          fontFeatures: <ui.FontFeature>[
                            ui.FontFeature.tabularFigures(),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Estimated VDOT Score'.tr(),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '{tier} tier · Based on your best personal record ({distance}m in {time})'
                              .trWith({
                                'tier': vdotLabel.tr(),
                                'distance': baselineDistance.toInt(),
                                'time': _formatDuration(baselineTime),
                              }),
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.7),
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              const Divider(color: Colors.white10, height: 1),
              const SizedBox(height: 16),
              Text(
                'Riegel Race Predictions'.tr(),
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                  fontSize: 14,
                ),
              ),
              const SizedBox(height: 12),
              Column(
                children: [
                  for (int index = 0; index < projections.length; index++) ...[
                    if (index > 0)
                      const Divider(color: Colors.white10, height: 1),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              projections[index].distanceLabel.tr(),
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                                fontSize: 13.5,
                              ),
                            ),
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                _formatDuration(
                                  projections[index].predictedTime,
                                ),
                                style: const TextStyle(
                                  color: Color(0xFF38BDF8),
                                  fontWeight: FontWeight.w900,
                                  fontSize: 13.5,
                                  fontFeatures: <ui.FontFeature>[
                                    ui.FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${_formatDuration(Duration(seconds: (projections[index].averagePace.inSeconds * (UnitPreferencesService.instance.isImperial ? UnitPreferencesService.milesToKm : 1.0)).round()))} ${UnitPreferencesService.instance.isImperial ? '/mi' : '/km'}',
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.5),
                                  fontSize: 11,
                                  fontFeatures: const <ui.FontFeature>[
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
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  String _formatDuration(Duration d) => RunCyraFormatters.formatDuration(d);
}

class _LabPalette {
  const _LabPalette({
    required this.accent,
    required this.top,
    required this.panel,
  });

  final Color accent;
  final Color top;
  final Color panel;
}
