import '../../widgets/common/apple_metric_score_card.dart';
import '../../widgets/cyra/cyra_refresh_scope.dart';
import 'package:flutter/material.dart';
import '../../widgets/cyra/cyra_focusable_tap.dart';

import '../../models/user_profile.dart';
import '../../models/weekly_os_models.dart';
import '../../services/weekly/weekly_os_service.dart';
import 'client_plan_export_screen.dart';
import '../../localization/app_strings.dart';
import '../../widgets/cyra/cyra_route_title.dart';
import '../../theme/app_theme.dart';

class WeeklyOperatingSystemScreen extends StatefulWidget {
  const WeeklyOperatingSystemScreen({super.key, required this.profile});

  final UserProfile profile;

  @override
  State<WeeklyOperatingSystemScreen> createState() =>
      _WeeklyOperatingSystemScreenState();
}

class _WeeklyOperatingSystemScreenState
    extends State<WeeklyOperatingSystemScreen> {
  final WeeklyOsService _service = WeeklyOsService();

  WeeklyOsSnapshot? _snapshot;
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
    final accent = _accentFor(snapshot?.weekScore ?? 0);

    return CyraRefreshScope(
      onRefresh: () => _load(forceRefresh: true),
      child: Scaffold(
        backgroundColor: Colors.black,
        body: DecoratedBox(
          decoration: const BoxDecoration(color: Colors.black),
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
                    child: ListView(
                      physics: const BouncingScrollPhysics(
                        parent: AlwaysScrollableScrollPhysics(),
                      ),
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
                      children: [
                        _buildTopBar(),
                        const SizedBox(height: 16),
                        if (snapshot != null) ...[
                          _buildHero(snapshot, accent),
                          const SizedBox(height: 18),
                          _buildMetrics(snapshot),
                          const SizedBox(height: 18),
                          _buildRhythm(snapshot),
                          const SizedBox(height: 18),
                          _buildPressures(snapshot),
                        ],
                      ],
                    ),
                  ),
          ),
        ),
      ),
    );
  }

  Widget _buildTopBar() {
    return Row(
      children: [
        _ghostButton(
          icon: Icons.arrow_back_ios_new_rounded,
          label: '',
          onTap: () => Navigator.of(context).pop(),
        ),
        const Spacer(),
        Semantics(
          header: true,
          headingLevel: 1,
          child: Text(
            'Weekly OS'.tr(),
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        const Spacer(),
        _ghostButton(
          icon: Icons.ios_share_rounded,
          label: 'Export',
          onTap: _openPlanExport,
        ),
        const SizedBox(width: 8),
        _ghostButton(
          icon: Icons.refresh_rounded,
          label: 'Refresh',
          onTap: () => _load(forceRefresh: true),
        ),
      ],
    );
  }

  Widget _buildHero(WeeklyOsSnapshot snapshot, Color accent) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFF1C1C1E),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.08),
          width: 0.5,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'A week with rhythm beats a week full of effort.'.tr(),
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w900,
                    height: 1.08,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  snapshot.weekSummary,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Colors.white.withValues(alpha: 0.76),
                    height: 1.46,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 16),
          _scoreOrb(snapshot.weekScore, snapshot.weekLabel, accent),
        ],
      ),
    );
  }

  Widget _buildMetrics(WeeklyOsSnapshot snapshot) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader(
          'Week signals',
          'This layer is stronger than weekly summaries because it turns the week into an operating rhythm instead of a pile of completed days.',
        ),
        const SizedBox(height: 12),
        ...snapshot.metrics.map(
          (metric) => Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFF1C1C1E),
              borderRadius: BorderRadius.circular(16),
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
                    Expanded(
                      child: Text(
                        metric.label,
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                            ),
                      ),
                    ),
                    Text(
                      metric.status,
                      style: TextStyle(
                        color: metric.accent,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  '${metric.value} ${metric.unit}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w900,
                    fontSize: 28,
                  ),
                ),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: LinearProgressIndicator(
                    value: metric.progress.clamp(0.0, 1.0),
                    minHeight: 8,
                    color: metric.accent,
                    backgroundColor: SovereignColors.progressTrack,
                    semanticsLabel: metric.label,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  metric.summary,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Colors.white.withValues(alpha: 0.72),
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildRhythm(WeeklyOsSnapshot snapshot) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader(
          'Week rhythm',
          'The point is not to fill every day equally. The point is to give each day a role the system can recover from and build on.',
        ),
        const SizedBox(height: 12),
        ...snapshot.rhythm.map(
          (card) => Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: const Color(0xFF1C1C1E),
              borderRadius: BorderRadius.circular(16),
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
                    Expanded(
                      child: Text(
                        '${card.title} • ${card.dayLabel}',
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    Text(
                      card.modeLabel,
                      style: TextStyle(
                        color: card.accent,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  card.summary,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Colors.white.withValues(alpha: 0.74),
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  card.guardrail,
                  style: TextStyle(
                    color: card.accent,
                    fontWeight: FontWeight.w700,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPressures(WeeklyOsSnapshot snapshot) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader(
          'Week pressures',
          'A stronger weekly system makes the likely bend points explicit before they turn into a bad weekend or a wasted peak day.',
        ),
        const SizedBox(height: 12),
        ...snapshot.pressures.map(
          (pressure) => Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: pressure.accent.withValues(alpha: 0.18),
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: pressure.accent.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(
                    pressure.positive
                        ? Icons.trending_up_rounded
                        : Icons.warning_amber_rounded,
                    color: pressure.accent,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              pressure.title,
                              style: Theme.of(context).textTheme.titleMedium
                                  ?.copyWith(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w800,
                                  ),
                            ),
                          ),
                          Text(
                            pressure.levelLabel,
                            style: TextStyle(
                              color: pressure.accent,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        pressure.summary,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Colors.white.withValues(alpha: 0.72),
                          height: 1.45,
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

  Widget _sectionHeader(String title, String body) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          headingLevel: 2,
          child: Text(
            title,
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          body,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            color: Colors.white.withValues(alpha: 0.68),
            height: 1.45,
          ),
        ),
      ],
    );
  }

  Widget _ghostButton({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return CyraFocusableTap(
      useMaterialInk: true,
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Ink(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: const Color(0xFF1C1C1E),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFF8E8E93), width: 1.0),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: Colors.white, size: 18),
            const SizedBox(width: 8),
            Text(
              label,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _scoreOrb(int score, String label, Color accent) {
    return AppleScoreOrb(
      score: score,
      label: label,
      accent: accent,
      size: 78,
      strokeWidth: 5.5,
    );
  }

  Color _accentFor(int score) {
    if (score >= 80) return const Color(0xFF22C55E);
    if (score >= 60) return const Color(0xFF38BDF8);
    return const Color(0xFFF59E0B);
  }

  void _openPlanExport() {
    Navigator.push(
      context,
      cyraPageRoute(
        routeName: '/client_plan_export_screen',
        title: 'Client Plan Export',
        builder: (context) => ClientPlanExportScreen(profile: widget.profile),
      ),
    );
  }
}
