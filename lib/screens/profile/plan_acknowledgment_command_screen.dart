import '../../widgets/common/apple_metric_score_card.dart';
import '../../widgets/cyra/cyra_refresh_scope.dart';
import 'package:flutter/material.dart';
import '../../widgets/cyra/cyra_focusable_tap.dart';

import '../../models/plan_acknowledgment_models.dart';
import '../../models/user_profile.dart';
import '../../services/plan_export/plan_acknowledgment_service.dart';
import '../../localization/app_strings.dart';
import '../../theme/app_theme.dart';

class PlanAcknowledgmentCommandScreen extends StatefulWidget {
  const PlanAcknowledgmentCommandScreen({super.key, required this.profile});

  final UserProfile profile;

  @override
  State<PlanAcknowledgmentCommandScreen> createState() =>
      _PlanAcknowledgmentCommandScreenState();
}

class _PlanAcknowledgmentCommandScreenState
    extends State<PlanAcknowledgmentCommandScreen> {
  final PlanAcknowledgmentService _service = PlanAcknowledgmentService();

  PlanAcknowledgmentSnapshot? _snapshot;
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
    final accent = _accentFor(snapshot?.commandScore ?? 0);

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
                          _buildCommitmentCards(snapshot),
                          const SizedBox(height: 18),
                          _buildCheckpoints(snapshot),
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
            'Plan Commitment'.tr(),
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
          icon: Icons.verified_rounded,
          label: 'Acknowledge',
          onTap: _acknowledgePlan,
        ),
      ],
    );
  }

  Widget _buildHero(PlanAcknowledgmentSnapshot snapshot, Color accent) {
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
                  'A plan that gets confirmed is stronger than a plan that just gets shared.'
                      .tr(),
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w900,
                    height: 1.08,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  snapshot.commandSummary,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Colors.white.withValues(alpha: 0.76),
                    height: 1.48,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  snapshot.isAcknowledged
                      ? 'Locked ${_formatDate(snapshot.acknowledgedAt)}'
                      : 'Waiting for explicit commitment',
                  style: TextStyle(color: accent, fontWeight: FontWeight.w800),
                ),
              ],
            ),
          ),
          const SizedBox(width: 16),
          _scoreOrb(snapshot.commandScore, snapshot.commandLabel, accent),
        ],
      ),
    );
  }

  Widget _buildMetrics(PlanAcknowledgmentSnapshot snapshot) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader(
          'Commitment signals',
          'This layer adds value because it closes the gap between export and execution instead of assuming a plan will carry itself.',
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

  Widget _buildCommitmentCards(PlanAcknowledgmentSnapshot snapshot) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader(
          'Follow-through board',
          'A stronger commitment system keeps the plan alive with visible operating pressure, not just one confirmation tap.',
        ),
        const SizedBox(height: 12),
        ...snapshot.commitmentCards.map(
          (card) => Container(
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
                        card.title,
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                            ),
                      ),
                    ),
                    Text(
                      card.status,
                      style: TextStyle(
                        color: card.accent,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: LinearProgressIndicator(
                    value: card.progress.clamp(0.0, 1.0),
                    minHeight: 8,
                    color: card.accent,
                    backgroundColor: SovereignColors.progressTrack,
                    semanticsLabel: card.title,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  card.summary,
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

  Widget _buildCheckpoints(PlanAcknowledgmentSnapshot snapshot) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader(
          'Execution checkpoints',
          'This is where the exported plan becomes real. Each closure reduces drift and makes the plan easier to actually carry.',
        ),
        const SizedBox(height: 12),
        ...snapshot.checkpoints.map(
          (checkpoint) => Container(
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: checkpoint.accent.withValues(alpha: 0.18),
              ),
            ),
            child: CheckboxListTile(
              value: checkpoint.completed,
              onChanged: (_) => _toggleCheckpoint(checkpoint.id),
              activeColor: checkpoint.accent,
              checkColor: const Color(0xFF071018),
              controlAffinity: ListTileControlAffinity.leading,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 8,
              ),
              title: Text(
                checkpoint.title,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                ),
              ),
              subtitle: Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  checkpoint.summary,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Colors.white.withValues(alpha: 0.70),
                    height: 1.42,
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 4),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: _resetPlan,
            icon: const Icon(Icons.restart_alt_rounded),
            label: Text('Reset commitment loop'.tr()),
          ),
        ),
      ],
    );
  }

  Future<void> _acknowledgePlan() async {
    final snapshot = _snapshot;
    if (snapshot == null) return;
    await _service.acknowledgePlan(planSignature: snapshot.planSignature);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Plan acknowledged. The follow-through loop is now live.'.tr(),
        ),
      ),
    );
    await _load();
  }

  Future<void> _toggleCheckpoint(String checkpointId) async {
    final snapshot = _snapshot;
    if (snapshot == null) return;
    await _service.toggleCheckpoint(
      planSignature: snapshot.planSignature,
      checkpointId: checkpointId,
    );
    await _load();
  }

  Future<void> _resetPlan() async {
    final snapshot = _snapshot;
    if (snapshot == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: Semantics(
          header: true,
          headingLevel: 2,
          child: Text('Reset commitment loop?'.tr(dialogCtx)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(false),
            child: Text('Cancel'.tr(dialogCtx)),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(true),
            style: TextButton.styleFrom(
              foregroundColor: const Color(0xFFFF3B30),
            ),
            child: Text('Reset'.tr(dialogCtx)),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await _service.resetPlan(planSignature: snapshot.planSignature);
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('Commitment loop reset.'.tr())));
    await _load();
  }

  String _formatDate(DateTime? value) {
    if (value == null) {
      return 'now';
    }
    final day = value.day.toString().padLeft(2, '0');
    final month = value.month.toString().padLeft(2, '0');
    final hour = value.hour.toString().padLeft(2, '0');
    final minute = value.minute.toString().padLeft(2, '0');
    return '$day.$month. ${value.year} $hour:$minute';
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
