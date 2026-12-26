import '../../widgets/common/apple_metric_score_card.dart';
import '../../widgets/cyra/cyra_refresh_scope.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../models/health_records_models.dart';
import '../../models/user_profile.dart';
import '../../models/wellness_functional_age.dart';
import '../../services/health/health_records_service.dart';
import '../../localization/app_strings.dart';

class HealthRecordsVaultScreen extends StatefulWidget {
  const HealthRecordsVaultScreen({
    super.key,
    required this.profile,
    this.functionalAgeInsight,
  });

  final UserProfile profile;
  final WellnessFunctionalAgeInsight? functionalAgeInsight;

  @override
  State<HealthRecordsVaultScreen> createState() =>
      _HealthRecordsVaultScreenState();
}

class _HealthRecordsVaultScreenState extends State<HealthRecordsVaultScreen> {
  final HealthRecordsService _service = HealthRecordsService();

  HealthRecordsSnapshot? _snapshot;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _isLoading = true);
    final snapshot = await _service.build(
      profile: widget.profile,
      functionalAgeInsight: widget.functionalAgeInsight,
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
    final accent = _accentFor(snapshot?.biologyScore ?? 0);

    return CyraRefreshScope(
      onRefresh: _load,
      child: Scaffold(
        backgroundColor: const Color(0xFF090B10),
        body: Container(
          decoration: BoxDecoration(
            color: const Color(0xFF090B10),
            gradient: RadialGradient(
              center: const Alignment(0.0, -0.9),
              radius: 1.1,
              colors: [accent.withValues(alpha: 0.05), Colors.transparent],
            ),
          ),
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
                          _buildQuickAdd(snapshot),
                          const SizedBox(height: 18),
                          _buildPriorityBoard(snapshot),
                          const SizedBox(height: 18),
                          _buildTrendBoard(snapshot),
                          const SizedBox(height: 18),
                          _buildMissingSignals(snapshot),
                          const SizedBox(height: 18),
                          _buildTimeline(snapshot),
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
        _glassButton(
          icon: Icons.arrow_back_rounded,
          label: 'Back'.tr(),
          onTap: () => Navigator.of(context).pop(),
        ),
        const Spacer(),
        Semantics(
          header: true,
          headingLevel: 2,
          child: Text(
            'Health Records'.tr(),
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w700,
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
      ],
    );
  }

  Widget _buildHero(HealthRecordsSnapshot snapshot, Color accent) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFF13161F),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.08),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.35),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Biomarkers & Lab Records'.tr(),
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  snapshot.biologySummary,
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
                    _infoChip(
                      icon: Icons.verified_user_rounded,
                      label:
                          '${snapshot.dataConfidence}/100 ${snapshot.dataConfidenceLabel}',
                    ),
                    _infoChip(
                      icon: Icons.folder_copy_rounded,
                      label: '${snapshot.records.length} panels stored',
                    ),
                  ],
                ),
                if (snapshot.functionalAgeBridge.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(
                    snapshot.functionalAgeBridge,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Colors.white.withValues(alpha: 0.65),
                      height: 1.4,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 16),
          _scoreOrb(snapshot.biologyScore, snapshot.biologyLabel, accent),
        ],
      ),
    );
  }

  Widget _buildQuickAdd(HealthRecordsSnapshot snapshot) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader(
          'Starter Lab Panels'.tr(),
          'Choose a starter panel to begin tracking key recovery and metabolic biomarkers.'
              .tr(),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            _actionTile(
              icon: Icons.bolt_rounded,
              title: 'Performance panel',
              subtitle: 'Ferritin, D, B12, magnesium',
              color: const Color(0xFF22C55E),
              onTap: () => _addRecord(HealthRecordTemplateKind.performance),
            ),
            _actionTile(
              icon: Icons.healing_rounded,
              title: 'Recovery panel',
              subtitle: 'Inflammation and thyroid pressure',
              color: const Color(0xFFF97316),
              onTap: () => _addRecord(HealthRecordTemplateKind.recovery),
            ),
            _actionTile(
              icon: Icons.favorite_rounded,
              title: 'Metabolic panel',
              subtitle: 'Glucose, HbA1c, lipids',
              color: const Color(0xFF38BDF8),
              onTap: () => _addRecord(HealthRecordTemplateKind.metabolic),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildPriorityBoard(HealthRecordsSnapshot snapshot) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader(
          'Priority Biomarkers'.tr(),
          'Key markers requiring attention based on your current physiological load.'
              .tr(),
        ),
        const SizedBox(height: 12),
        if (snapshot.priorityCards.isEmpty)
          _emptyState(
            'No urgent biomarker flags',
            'As you add panels, this board will immediately surface the biggest recovery or metabolic bottlenecks instead of burying them in raw numbers.',
          )
        else
          ...snapshot.priorityCards.map(
            (card) => Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: card.accent.withValues(alpha: 0.18)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: card.accent.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(
                      Icons.priority_high_rounded,
                      color: card.accent,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          card.label,
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                              ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${card.valueLabel} • ${card.statusLabel}',
                          style: TextStyle(
                            color: card.accent,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          card.summary,
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(
                                color: Colors.white.withValues(alpha: 0.74),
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

  Widget _buildTrendBoard(HealthRecordsSnapshot snapshot) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader(
          'Biomarker trend board',
          'Each marker keeps its own reference lane, so you can read biology like a control room instead of a one-off PDF.',
        ),
        const SizedBox(height: 12),
        if (snapshot.trendCards.isEmpty)
          _emptyState(
            'No biomarker trends yet',
            'Add one panel and the vault starts building optimal windows, deltas, and quick interpretation for each marker.',
          )
        else
          ...snapshot.trendCards.map(
            (card) => Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: card.accent.withValues(alpha: 0.18)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          card.label,
                          style: Theme.of(context).textTheme.titleSmall
                              ?.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                              ),
                        ),
                      ),
                      Text(
                        card.deltaLabel,
                        style: TextStyle(
                          color: card.accent,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Latest {latest} • best window {window}'.trWith({
                      'latest': card.latestLabel,
                      'window': card.bestWindowLabel,
                    }),
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Colors.white.withValues(alpha: 0.64),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    card.summary,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: Colors.white.withValues(alpha: 0.74),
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

  Widget _buildMissingSignals(HealthRecordsSnapshot snapshot) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader(
          'Missing signals',
          'A better product also makes absences visible. This board shows which labs would most improve confidence in your recovery and health read.',
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: snapshot.missingSignals
              .map((signal) => _pill(label: signal))
              .toList(growable: false),
        ),
      ],
    );
  }

  Widget _buildTimeline(HealthRecordsSnapshot snapshot) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader(
          'Panel timeline',
          'Every panel stays readable as a timeline event, so bloodwork becomes part of the health story instead of a file you forget exists.',
        ),
        const SizedBox(height: 12),
        if (snapshot.records.isEmpty)
          _emptyState(
            'Vault is empty',
            'Use one of the smart panel starters above and this timeline will immediately begin tracking source, date, and marker coverage.',
          )
        else
          ...snapshot.records.map(
            (record) => Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          record.title,
                          style: Theme.of(context).textTheme.titleSmall
                              ?.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                              ),
                        ),
                      ),
                      Text(
                        DateFormat('d MMM yyyy').format(record.collectedAt),
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.64),
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '{source} • {count} biomarkers'.trWith({
                      'source': record.source,
                      'count': record.readings.length,
                    }),
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Colors.white.withValues(alpha: 0.64),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    record.note,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: Colors.white.withValues(alpha: 0.74),
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: record.readings
                        .map(
                          (reading) => _pill(
                            label:
                                '${reading.label} ${reading.value.toStringAsFixed(_decimalsFor(reading.value))}',
                          ),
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

  Future<void> _addRecord(HealthRecordTemplateKind kind) async {
    await _service.addTemplateRecord(kind);
    await _load();
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Lab panel added to Health Records Vault'.tr())),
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

  Widget _glassButton({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Ink(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.08),
              width: 0.5,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: Colors.white, size: 16),
              const SizedBox(width: 6),
              Text(
                label,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _infoChip({required IconData icon, required String label}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.08),
          width: 0.5,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: Colors.white.withValues(alpha: 0.75), size: 13),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.82),
              fontWeight: FontWeight.w600,
              fontSize: 11.5,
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
    return SizedBox(
      width: 220,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Ink(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              color: const Color(0xFF13161F),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.08),
                width: 0.8,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(icon, color: color, size: 20),
                ),
                const SizedBox(height: 12),
                Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.65),
                    fontSize: 12,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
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
    return AppleScoreOrb(score: score, label: label, accent: accent, size: 118);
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

  int _decimalsFor(double value) {
    if ((value - value.round()).abs() < 0.01) {
      return 0;
    }
    if (value.abs() < 10) {
      return 1;
    }
    return 0;
  }
}
