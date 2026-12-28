import '../../widgets/common/apple_metric_score_card.dart';
import '../../widgets/cyra/cyra_refresh_scope.dart';
import 'package:flutter/material.dart';
import '../../widgets/cyra/cyra_focusable_tap.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../../models/client_plan_export_models.dart';
import '../../models/user_profile.dart';
import '../../services/plan_export/client_plan_export_service.dart';
import 'plan_acknowledgment_command_screen.dart';
import '../../localization/app_strings.dart';
import '../../widgets/cyra/cyra_route_title.dart';
import '../../theme/app_theme.dart';

class ClientPlanExportScreen extends StatefulWidget {
  const ClientPlanExportScreen({super.key, required this.profile});

  final UserProfile profile;

  @override
  State<ClientPlanExportScreen> createState() => _ClientPlanExportScreenState();
}

class _ClientPlanExportScreenState extends State<ClientPlanExportScreen> {
  final ClientPlanExportService _service = ClientPlanExportService();

  ClientPlanExportSnapshot? _snapshot;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _isLoading = true);
    final snapshot = await _service.build(profile: widget.profile);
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
    final accent = _accentFor(snapshot?.exportScore ?? 0);

    return CyraRefreshScope(
      onRefresh: _load,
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
                    onRefresh: _load,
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
                          _buildSections(snapshot),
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
            'Plan Export'.tr(),
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        const Spacer(),
        CyraRefreshButton(
          onRefresh: _load,
          iconColor: Colors.white,
          backgroundColor: Colors.white.withValues(alpha: 0.12),
          visualSize: 36,
        ),
        const SizedBox(width: 8),
        _ghostButton(
          icon: Icons.task_alt_rounded,
          label: 'Commit',
          onTap: _openCommitment,
        ),
        const SizedBox(width: 8),
        _ghostButton(
          icon: Icons.copy_all_rounded,
          label: 'Copy',
          onTap: _copyPlan,
        ),
        const SizedBox(width: 8),
        _ghostButton(
          icon: Icons.share_rounded,
          label: 'Share',
          onTap: _sharePlan,
        ),
      ],
    );
  }

  Widget _buildHero(ClientPlanExportSnapshot snapshot, Color accent) {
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
                  snapshot.headerTitle,
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w900,
                    height: 1.08,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  snapshot.headerSubtitle,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Colors.white.withValues(alpha: 0.76),
                    height: 1.46,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  snapshot.exportSummary,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Colors.white.withValues(alpha: 0.64),
                    height: 1.42,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 16),
          _scoreOrb(snapshot.exportScore, snapshot.exportLabel, accent),
        ],
      ),
    );
  }

  Widget _buildMetrics(ClientPlanExportSnapshot snapshot) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader(
          'Export quality',
          'The point of this layer is not just to send something out. It is to translate internal command logic into a plan a client can actually follow.',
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

  Widget _buildSections(ClientPlanExportSnapshot snapshot) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader(
          'Client-facing plan',
          'Each section translates orchestration into simple, usable language so the client sees the plan, not the machinery behind it.',
        ),
        const SizedBox(height: 12),
        ...snapshot.sections.map(
          (section) => Container(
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
                Text(
                  section.title,
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  section.summary,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Colors.white.withValues(alpha: 0.74),
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 12),
                ...section.bullets.map(
                  (bullet) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Icon(
                            Icons.circle,
                            size: 8,
                            color: section.accent,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            bullet,
                            style: Theme.of(context).textTheme.bodyMedium
                                ?.copyWith(
                                  color: Colors.white.withValues(alpha: 0.70),
                                  height: 1.42,
                                ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _copyPlan() async {
    final snapshot = _snapshot;
    if (snapshot == null) return;
    await Clipboard.setData(ClipboardData(text: snapshot.shareText));
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('Plan copied to clipboard.'.tr())));
  }

  Future<void> _sharePlan() async {
    final snapshot = _snapshot;
    if (snapshot == null) return;
    await SharePlus.instance.share(
      ShareParams(text: snapshot.shareText, subject: snapshot.headerTitle),
    );
  }

  void _openCommitment() {
    Navigator.push(
      context,
      cyraPageRoute(
        routeName: '/plan_acknowledgment_command_screen',
        title: 'Plan Acknowledgment Command',
        builder: (context) =>
            PlanAcknowledgmentCommandScreen(profile: widget.profile),
      ),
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
}
