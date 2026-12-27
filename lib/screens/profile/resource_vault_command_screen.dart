import '../../widgets/common/apple_metric_score_card.dart';
import '../../widgets/cyra/modal_semantics_scope.dart';
import '../../widgets/cyra/cyra_refresh_scope.dart';
import 'package:flutter/material.dart';
import '../../widgets/cyra/cyra_focusable_tap.dart';
import 'package:intl/intl.dart';

import '../../models/resource_vault_models.dart';
import '../../models/user_profile.dart';
import '../../services/resources/resource_vault_service.dart';
import '../../localization/app_strings.dart';
import '../../theme/app_theme.dart';

class ResourceVaultCommandScreen extends StatefulWidget {
  const ResourceVaultCommandScreen({super.key, required this.profile});

  final UserProfile profile;

  @override
  State<ResourceVaultCommandScreen> createState() =>
      _ResourceVaultCommandScreenState();
}

class _ResourceVaultCommandScreenState
    extends State<ResourceVaultCommandScreen> {
  final ResourceVaultService _service = ResourceVaultService();

  ResourceVaultSnapshot? _snapshot;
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
    final accent = _accentFor(snapshot?.vaultScore ?? 0);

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
                          _buildRecommendations(snapshot),
                          const SizedBox(height: 18),
                          _buildCollections(snapshot),
                          const SizedBox(height: 18),
                          _buildRecentProgress(snapshot),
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
            'Resource Vault Command'.tr(),
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w800,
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
      ],
    );
  }

  Widget _buildHero(ResourceVaultSnapshot snapshot, Color accent) {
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
                  'Content that knows when it matters.'.tr(),
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w900,
                    height: 1.08,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  snapshot.vaultSummary,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Colors.white.withValues(alpha: 0.76),
                    height: 1.48,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 16),
          _scoreOrb(snapshot.vaultScore, snapshot.vaultLabel, accent),
        ],
      ),
    );
  }

  Widget _buildMetrics(ResourceVaultSnapshot snapshot) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader(
          'Vault operating signals',
          'The content layer is only premium when it helps the user choose the next best resource instead of wandering a big library.',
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
                    Text(
                      metric.label,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const Spacer(),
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
                  '${metric.value}${metric.unit.isEmpty ? '' : ' ${metric.unit}'}',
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
                    backgroundColor: Colors.white.withValues(alpha: 0.10),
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

  Widget _buildRecommendations(ResourceVaultSnapshot snapshot) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader(
          'Open-now queue',
          'This is the real upgrade over a normal resource page: the app tells you what to open now and why it is the highest-leverage piece of content.',
        ),
        const SizedBox(height: 12),
        ...snapshot.recommendations.map(
          (recommendation) => Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: recommendation.item.accent.withValues(alpha: 0.18),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        recommendation.item.title,
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                            ),
                      ),
                    ),
                    Text(
                      recommendation.priorityLabel,
                      style: TextStyle(
                        color: recommendation.item.accent,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  '${recommendation.item.type.label} • ${recommendation.item.minutes} min • ${recommendation.item.energyTag}',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.62),
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  recommendation.reason,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Colors.white.withValues(alpha: 0.72),
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton(
                        onPressed: () =>
                            _showResourceDetail(recommendation.item),
                        child: Text('Open resource'.tr()),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => _markCompleted(recommendation.item.id),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                        ),
                        child: Text('Mark complete'.tr()),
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

  Widget _buildCollections(ResourceVaultSnapshot snapshot) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader(
          'Smart collections',
          'Collections are grouped by job to be done, not by file type. That makes the vault feel intentional instead of like storage.',
        ),
        const SizedBox(height: 12),
        ...snapshot.collections.map(
          (collection) => Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: collection.accent.withValues(alpha: 0.18),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  collection.title,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  collection.summary,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Colors.white.withValues(alpha: 0.72),
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: collection.items
                      .map(
                        (item) =>
                            _pill(label: '${item.title} • ${item.minutes}m'),
                      )
                      .toList(growable: false),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildRecentProgress(ResourceVaultSnapshot snapshot) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader(
          'Recent content memory',
          'The app remembers what has actually been consumed, which means the vault can keep evolving instead of recommending the same dead content forever.',
        ),
        const SizedBox(height: 12),
        if (snapshot.recentProgress.isEmpty)
          _emptyState(
            'No resource completions yet',
            'As soon as content is completed, the vault starts learning what has already been used and what should come next.',
          )
        else
          ...snapshot.recentProgress.map(
            (entry) => Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      entry.itemId.replaceAll('_', ' '),
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  Text(
                    DateFormat('d MMM').format(entry.completedAt),
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.62),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Future<void> _markCompleted(String itemId) async {
    await _service.markCompleted(itemId);
    await _load();
  }

  Future<void> _showResourceDetail(ResourceVaultItem item) async {
    await showCyraModalBottomSheet<void>(
      context: context,
      semanticLabel: item.title.trim().isNotEmpty
          ? item.title.trim()
          : 'Education module'.tr(context),
      backgroundColor: AppTheme.primaryLightGray,
      builder: (context) {
        return Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                headingLevel: 2,
                child: Text(
                  item.title,
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                item.summary,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Colors.white.withValues(alpha: 0.72),
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _pill(label: item.type.label),
                  _pill(label: '${item.minutes} min'),
                  _pill(label: item.energyTag),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                'This command layer is intentionally short-form: the resource should be something you can actually use today, not something that lives in backlog guilt.'
                    .tr(),
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Colors.white.withValues(alpha: 0.72),
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () async {
                    final navigator = Navigator.of(context);
                    await _markCompleted(item.id);
                    if (!mounted) return;
                    navigator.pop();
                  },
                  child: Text('Complete and close'.tr()),
                ),
              ),
            ],
          ),
        );
      },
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

  Widget _pill({required String label}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: Colors.white.withValues(alpha: 0.88),
          fontWeight: FontWeight.w700,
          fontSize: 12,
        ),
      ),
    );
  }

  Widget _emptyState(String title, String body) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            body,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Colors.white.withValues(alpha: 0.7),
              height: 1.45,
            ),
          ),
        ],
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
    if (score >= 80) {
      return const Color(0xFF22C55E);
    }
    if (score >= 62) {
      return const Color(0xFF38BDF8);
    }
    return const Color(0xFFF97316);
  }
}
