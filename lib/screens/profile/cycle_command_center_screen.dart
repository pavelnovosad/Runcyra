import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import '../../widgets/cyra/cyra_focusable_tap.dart';
import '../../widgets/cyra/cyra_refresh_scope.dart';
import 'package:intl/intl.dart';

import '../../localization/app_strings.dart';
import '../../models/cycle_command_models.dart';
import '../../services/health/cycle_command_service.dart';
import '../../widgets/space_command_surfaces.dart';

class CycleCommandCenterScreen extends StatefulWidget {
  const CycleCommandCenterScreen({super.key});

  @override
  State<CycleCommandCenterScreen> createState() =>
      _CycleCommandCenterScreenState();
}

class _CycleCommandCenterScreenState extends State<CycleCommandCenterScreen> {
  final CycleCommandService _service = CycleCommandService();

  CycleCommandSnapshot? _snapshot;
  CycleCommandSettings? _settings;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool forceRefresh = false}) async {
    setState(() => _isLoading = true);
    final settings = await _service.loadSettings();
    final snapshot = await _service.build(
      settingsOverride: settings,
      forceRefresh: forceRefresh,
    );
    if (!mounted) {
      return;
    }
    setState(() {
      _settings = settings;
      _snapshot = snapshot;
      _isLoading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final snapshot = _snapshot;
    final accent = _accentFor(snapshot?.cycleScore ?? 0);

    return CyraRefreshScope(
      onRefresh: () => _load(forceRefresh: true),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SpaceCommandScaffold(
          accent: accent,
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
                        if (snapshot != null && _settings != null) ...[
                          _buildHero(snapshot, accent),
                          const SizedBox(height: 18),
                          _buildCycleControls(_settings!),
                          const SizedBox(height: 18),
                          _buildMetrics(snapshot),
                          const SizedBox(height: 18),
                          _buildPhaseCards(snapshot),
                          const SizedBox(height: 18),
                          _buildActionBoard(snapshot),
                          const SizedBox(height: 18),
                          _buildRecentLogs(snapshot),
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
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 420) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  SpaceGhostButton(
                    icon: Icons.arrow_back_rounded,
                    label: 'Back',
                    onTap: () => Navigator.of(context).pop(),
                  ),
                  const Spacer(),
                  CyraRefreshButton(
                    onRefresh: () => _load(forceRefresh: true),
                    iconColor: Colors.white,
                    backgroundColor: Colors.white.withValues(alpha: 0.12),
                    visualSize: 36,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Semantics(
                header: true,
                headingLevel: 1,
                child: Text(
                  'Cycle Command Center'.tr(),
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ],
          );
        }

        return Row(
          children: [
            SpaceGhostButton(
              icon: Icons.arrow_back_rounded,
              label: 'Back',
              onTap: () => Navigator.of(context).pop(),
            ),
            const Spacer(),
            Semantics(
              header: true,
              headingLevel: 2,
              child: Text(
                'Cycle Command Center'.tr(),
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
      },
    );
  }

  Widget _buildHero(CycleCommandSnapshot snapshot, Color accent) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: spacePanelDecoration(accent, radius: 20),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth < 620;
          final body = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Hormonal Rhythm & Phase'.tr(),
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.3,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                snapshot.cycleSummary,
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
                    icon: Icons.auto_graph_rounded,
                    label:
                        'Day ${snapshot.dayOfCycle} • ${snapshot.currentPhase.label}',
                  ),
                  _infoChip(
                    icon: Icons.event_repeat_rounded,
                    label: 'Next phase in ${snapshot.nextPhaseInDays} d',
                  ),
                ],
              ),
            ],
          );

          if (compact) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                body,
                const SizedBox(height: 18),
                Center(
                  child: SpaceHeroOrb(
                    score: snapshot.cycleScore,
                    label: snapshot.cycleLabel,
                    accent: accent,
                    size: 110,
                  ),
                ),
              ],
            );
          }

          return Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(child: body),
              const SizedBox(width: 20),
              SpaceHeroOrb(
                score: snapshot.cycleScore,
                label: snapshot.cycleLabel,
                accent: accent,
                size: 118,
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildCycleControls(CycleCommandSettings settings) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader(
          'Cycle configuration and symptom truth',
          'This is where the product gets better than a simple period tracker: cycle structure is editable, but daily symptoms can still override theory.',
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Cycle structure'.tr(),
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 12),
              Semantics(
                role: SemanticsRole.radioGroup,
                container: true,
                explicitChildNodes: true,
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _presetButton(
                      label: '26d cycle',
                      selected: settings.cycleLengthDays == 26,
                      onTap: () =>
                          _saveSettings(settings.copyWith(cycleLengthDays: 26)),
                    ),
                    _presetButton(
                      label: '28d cycle',
                      selected: settings.cycleLengthDays == 28,
                      onTap: () =>
                          _saveSettings(settings.copyWith(cycleLengthDays: 28)),
                    ),
                    _presetButton(
                      label: '30d cycle',
                      selected: settings.cycleLengthDays == 30,
                      onTap: () =>
                          _saveSettings(settings.copyWith(cycleLengthDays: 30)),
                    ),
                    _presetButton(
                      label: '5d period',
                      selected: settings.periodLengthDays == 5,
                      onTap: () =>
                          _saveSettings(settings.copyWith(periodLengthDays: 5)),
                    ),
                    _presetButton(
                      label: '6d period',
                      selected: settings.periodLengthDays == 6,
                      onTap: () =>
                          _saveSettings(settings.copyWith(periodLengthDays: 6)),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Quick symptom logging'.tr(),
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _logChip('Cramps', 3),
                  _logChip('Low energy', 2),
                  _logChip('Headache', 2),
                  _logChip('Bloating', 2),
                  _logChip('Stable day', 1, positive: true),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildMetrics(CycleCommandSnapshot snapshot) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader(
          'Cycle operating signals',
          'The point is not just knowing the phase. The point is knowing what the phase is likely doing to recovery, stability, and training choice.',
        ),
        const SizedBox(height: 12),
        ...snapshot.metrics.map(
          (metric) => Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: metric.accent.withValues(alpha: 0.18)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        metric.label,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                            ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        metric.status,
                        maxLines: 2,
                        textAlign: TextAlign.right,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: metric.accent,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Align(
                  alignment: Alignment.centerLeft,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: RichText(
                      text: TextSpan(
                        text: metric.value,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w900,
                          fontSize: 28,
                        ),
                        children: [
                          TextSpan(
                            text: metric.unit.isEmpty ? '' : ' ${metric.unit}',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.58),
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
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

  Widget _buildPhaseCards(CycleCommandSnapshot snapshot) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader(
          'Phase translation cards',
          'This is where the cycle layer becomes truly useful: phase state gets translated into training and recovery language the rest of the app can act on.',
        ),
        const SizedBox(height: 12),
        ...snapshot.phaseCards.map(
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
                Text(
                  card.title,
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 10),
                Align(
                  alignment: Alignment.centerLeft,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      card.primaryValue,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w900,
                        fontSize: 28,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  card.secondaryValue,
                  style: TextStyle(
                    color: card.accent,
                    fontWeight: FontWeight.w800,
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

  Widget _buildActionBoard(CycleCommandSnapshot snapshot) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader(
          'Action board',
          'A cycle feature should be more than awareness. It should change what you do next, and when to trust symptoms over theory.',
        ),
        const SizedBox(height: 12),
        ...snapshot.actionCards.map(
          (card) => Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: card.accent.withValues(alpha: 0.24)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: card.accent.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    card.positive
                        ? Icons.north_east_rounded
                        : Icons.health_and_safety_rounded,
                    color: card.accent,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        card.title,
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        card.summary,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Colors.white.withValues(alpha: 0.78),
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

  Widget _buildRecentLogs(CycleCommandSnapshot snapshot) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader(
          'Recent symptom truth',
          'This board keeps the cycle layer honest by showing what actually happened recently, not just what the predicted phase suggested.',
        ),
        const SizedBox(height: 12),
        if (snapshot.recentLogs.isEmpty)
          _emptyState(
            'No cycle logs yet',
            'Use the quick symptom logging above and the app will begin tying phase data to real daily experience.',
          )
        else
          ...snapshot.recentLogs.map(
            (log) => Container(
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
                          DateFormat('d MMM yyyy').format(log.date),
                          style: Theme.of(context).textTheme.titleSmall
                              ?.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                              ),
                        ),
                      ),
                      Text(
                        'Flow {level}/4'.trWith({'level': log.flowLevel}),
                        style: TextStyle(
                          color: const Color(0xFFEC4899),
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  if (log.symptoms.isNotEmpty)
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: log.symptoms
                          .map((item) => _pill(label: item))
                          .toList(growable: false),
                    ),
                  if (log.note.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Text(
                      log.note,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: Colors.white.withValues(alpha: 0.72),
                        height: 1.45,
                      ),
                    ),
                  ],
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

  Widget _infoChip({required IconData icon, required String label}) {
    return SpaceInfoChip(
      icon: icon,
      label: label,
      accent: const Color(0xFFEC4899),
    );
  }

  Widget _presetButton({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: Semantics(
        button: false,
        selected: selected,
        checked: selected,
        inMutuallyExclusiveGroup: true,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(999),
          child: Ink(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              color: selected
                  ? const Color(0xFFEC4899).withValues(alpha: 0.18)
                  : Colors.white.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: selected
                    ? const Color(0xFFEC4899)
                    : Colors.white.withValues(alpha: 0.08),
              ),
            ),
            child: Text(
              label,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.92),
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _logChip(String label, int flowLevel, {bool positive = false}) {
    return CyraFocusableTap(
      useMaterialInk: true,
      onTap: () => _logCycle(label, flowLevel, positive: positive),
      borderRadius: BorderRadius.circular(999),
      child: Ink(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: (positive ? const Color(0xFF22C55E) : const Color(0xFFF97316))
              .withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          label,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w700,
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

  Color _accentFor(int score) {
    if (score >= 80) {
      return const Color(0xFF22C55E);
    }
    if (score >= 62) {
      return const Color(0xFFEC4899);
    }
    return const Color(0xFFF97316);
  }

  Future<void> _saveSettings(CycleCommandSettings settings) async {
    await _service.saveSettings(settings);
    await _load();
  }

  Future<void> _logCycle(
    String symptom,
    int flowLevel, {
    required bool positive,
  }) async {
    await _service.addLogEntry(
      flowLevel: flowLevel,
      symptoms: positive ? <String>[] : <String>[symptom],
      note: positive
          ? 'Stable day logged from quick action.'
          : '$symptom logged from quick action.',
    );
    await _load();
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Cycle log updated: {symptom}'.trWith({'symptom': symptom}),
        ),
      ),
    );
  }
}

extension on CycleCommandSettings {
  CycleCommandSettings copyWith({
    DateTime? lastCycleStart,
    int? cycleLengthDays,
    int? periodLengthDays,
  }) {
    return CycleCommandSettings(
      lastCycleStart: lastCycleStart ?? this.lastCycleStart,
      cycleLengthDays: cycleLengthDays ?? this.cycleLengthDays,
      periodLengthDays: periodLengthDays ?? this.periodLengthDays,
    );
  }
}
