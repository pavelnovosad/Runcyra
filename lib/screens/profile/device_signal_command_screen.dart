import 'dart:io';

import 'package:flutter/material.dart';
import '../../widgets/cyra/cyra_refresh_scope.dart';

import '../../models/device_signal_command_models.dart';
import '../../models/wellness_snapshot.dart';
import '../../services/wellness/device_signal_command_service.dart';
import '../../services/wellness/wellness_service.dart';
import '../../widgets/space_command_surfaces.dart';
import '../../localization/app_strings.dart';

class DeviceSignalCommandScreen extends StatefulWidget {
  const DeviceSignalCommandScreen({super.key, required this.onUpdated});

  final Future<void> Function() onUpdated;

  @override
  State<DeviceSignalCommandScreen> createState() =>
      _DeviceSignalCommandScreenState();
}

class _DeviceSignalCommandScreenState extends State<DeviceSignalCommandScreen> {
  final DeviceSignalCommandService _commandService =
      DeviceSignalCommandService();
  final WellnessService _wellnessService = WellnessService.instance;

  DeviceSignalSnapshot? _snapshot;
  bool _isLoading = true;
  bool _isWorking = false;

  bool get _isAndroid => Platform.isAndroid;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool forceRefresh = false}) async {
    setState(() => _isLoading = true);
    final snapshot = await _commandService.build(forceRefresh: forceRefresh);
    if (!mounted) {
      return;
    }
    setState(() {
      _snapshot = snapshot;
      _isLoading = false;
    });
  }

  Future<void> _runConnect() async {
    setState(() => _isWorking = true);
    final messenger = ScaffoldMessenger.of(context);
    final result = await _wellnessService.authorizePlatformSource();
    if (!mounted) {
      return;
    }
    setState(() => _isWorking = false);
    messenger.showSnackBar(SnackBar(content: Text(result.message)));
    await _load(forceRefresh: true);
    await widget.onUpdated();
  }

  Future<void> _runInstall() async {
    setState(() => _isWorking = true);
    final messenger = ScaffoldMessenger.of(context);
    final result = await _wellnessService.installHealthSource();
    if (!mounted) {
      return;
    }
    setState(() => _isWorking = false);
    messenger.showSnackBar(SnackBar(content: Text(result.message)));
  }

  Future<void> _openSettings() async {
    await _wellnessService.openPermissionSettings();
  }

  Future<void> _refreshAll() async {
    await _load(forceRefresh: true);
    await widget.onUpdated();
  }

  @override
  Widget build(BuildContext context) {
    final snapshot = _snapshot;
    final accent = _accentFor(snapshot?.commandScore ?? 0);

    return CyraRefreshScope(
      onRefresh: _refreshAll,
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
                    onRefresh: _refreshAll,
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
                          _buildActions(snapshot),
                          const SizedBox(height: 18),
                          _buildMetrics(snapshot),
                          const SizedBox(height: 18),
                          _buildRecommendations(snapshot),
                          const SizedBox(height: 18),
                          _buildCoverage(snapshot),
                          const SizedBox(height: 18),
                          _buildSourceLanes(snapshot),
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
                    onRefresh: _refreshAll,
                    iconColor: Colors.white,
                    backgroundColor: Colors.white.withValues(alpha: 0.12),
                    visualSize: 36,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Semantics(
                header: true,
                headingLevel: 2,
                child: Text(
                  'Device Signal Command'.tr(),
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
                'Device Signal Command'.tr(),
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const Spacer(),
            CyraRefreshButton(
              onRefresh: _refreshAll,
              iconColor: Colors.white,
              backgroundColor: Colors.white.withValues(alpha: 0.12),
              visualSize: 36,
            ),
          ],
        );
      },
    );
  }

  Widget _buildHero(DeviceSignalSnapshot snapshot, Color accent) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: spacePanelDecoration(accent, radius: 30),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth < 620;
          final body = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Connections are not enough. Decision quality is the goal.'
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
                  height: 1.46,
                ),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  _chip(
                    icon: Icons.hub_rounded,
                    title: 'Connected',
                    value: '${snapshot.connectedCount}',
                  ),
                  _chip(
                    icon: Icons.radar_rounded,
                    title: 'Detected',
                    value: '${snapshot.detectedCount}',
                  ),
                  _chip(
                    icon: Icons.favorite_rounded,
                    title: 'Platform',
                    value: snapshot.platformSourceLabel,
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
                const SizedBox(height: 16),
                Center(
                  child: SpaceHeroOrb(
                    score: snapshot.commandScore,
                    label: snapshot.commandLabel,
                    accent: accent,
                    size: 96,
                  ),
                ),
              ],
            );
          }

          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: body),
              const SizedBox(width: 16),
              Column(
                children: [
                  SpaceGlyph(accent: accent, size: 88),
                  const SizedBox(height: 10),
                  SpaceHeroOrb(
                    score: snapshot.commandScore,
                    label: snapshot.commandLabel,
                    accent: accent,
                    size: 112,
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildActions(DeviceSignalSnapshot snapshot) {
    return _panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionHeader(
            'Signal actions',
            'A better device layer gives the user the next highest-leverage move instead of a static provider list.',
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              if (_isAndroid && !snapshot.platformBuiltIn)
                OutlinedButton.icon(
                  onPressed: _isWorking ? null : _runInstall,
                  icon: const Icon(Icons.download_rounded),
                  label: Text('Install Health Connect'.tr()),
                ),
              FilledButton.icon(
                onPressed: _isWorking ? null : _runConnect,
                icon: const Icon(Icons.favorite_outline_rounded),
                label: Text(
                  snapshot.platformConnected
                      ? 'Refresh permissions'
                      : 'Connect platform source',
                ),
              ),
              OutlinedButton.icon(
                onPressed: _isWorking
                    ? null
                    : () async {
                        await _load(forceRefresh: true);
                        await widget.onUpdated();
                      },
                icon: const Icon(Icons.sync_rounded),
                label: Text('Refresh signal map'.tr()),
              ),
              TextButton(
                onPressed: _openSettings,
                child: Text('Open app settings'.tr()),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMetrics(DeviceSignalSnapshot snapshot) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader(
          'Operating signals',
          'These signals make source quality visible, so the user can understand whether a recommendation is sharp or running with blind spots.',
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
                    child: Text(
                      '${metric.value}${metric.unit.isEmpty ? '' : ' ${metric.unit}'}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w900,
                        fontSize: 28,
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

  Widget _buildRecommendations(DeviceSignalSnapshot snapshot) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader(
          'Opportunity board',
          'The value here is clarity. Instead of guessing which integration matters next, the app tells the user where extra signal depth will help most.',
        ),
        const SizedBox(height: 12),
        ...snapshot.recommendations.map(
          (card) => Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: card.accent.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: card.accent.withValues(alpha: 0.26)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  card.priorityLabel,
                  style: TextStyle(
                    color: card.accent,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  card.title,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  card.body,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Colors.white.withValues(alpha: 0.76),
                    height: 1.46,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCoverage(DeviceSignalSnapshot snapshot) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader(
          'Coverage lanes',
          'This is where the device layer starts outperforming normal integrations pages. It shows how source quality affects specific parts of the product.',
        ),
        const SizedBox(height: 12),
        ...snapshot.coverage.map(
          (lane) => Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: lane.accent.withValues(alpha: 0.18)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        lane.title,
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                            ),
                      ),
                    ),
                    Text(
                      '${lane.coverageScore}/100',
                      style: TextStyle(
                        color: lane.accent,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  lane.status,
                  style: TextStyle(
                    color: lane.accent,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  lane.summary,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Colors.white.withValues(alpha: 0.72),
                    height: 1.44,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSourceLanes(DeviceSignalSnapshot snapshot) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader(
          'Source lanes',
          'Every source is translated into reliability, contribution, and the current gap. That makes this screen much more actionable than a plain connected badge.',
        ),
        const SizedBox(height: 12),
        ...snapshot.sources.map((lane) {
          final accent = _sourceColor(lane.source.type);
          return Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: accent.withValues(alpha: 0.18)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(_sourceIcon(lane.source.type), color: accent),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            lane.source.name,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: 16,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            lane.reliabilityLabel,
                            style: TextStyle(
                              color: accent,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      '${lane.healthScore}/100',
                      style: TextStyle(
                        color: accent,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  lane.summary,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Colors.white.withValues(alpha: 0.74),
                    height: 1.44,
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: lane.contributionTags
                      .map(
                        (tag) => Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: accent.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            tag,
                            style: TextStyle(
                              color: accent,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      )
                      .toList(growable: false),
                ),
                const SizedBox(height: 10),
                Text(
                  'Gap: {gap}'.trWith({'gap': lane.gapLabel}),
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.62),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          );
        }),
      ],
    );
  }

  Widget _panel({required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: spacePanelDecoration(const Color(0xFF38BDF8)),
      child: child,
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
          style: Theme.of(
            context,
          ).textTheme.bodyMedium?.copyWith(color: Colors.white70, height: 1.45),
        ),
      ],
    );
  }

  Widget _chip({
    required IconData icon,
    required String title,
    required String value,
  }) {
    return SpaceInfoChip(
      icon: icon,
      label: '$title: $value',
      accent: const Color(0xFF38BDF8),
    );
  }

  Color _accentFor(int score) {
    if (score >= 82) {
      return const Color(0xFF22C55E);
    }
    if (score >= 64) {
      return const Color(0xFF38BDF8);
    }
    return const Color(0xFFF97316);
  }

  Color _sourceColor(WellnessSourceType type) {
    switch (type) {
      case WellnessSourceType.appleHealth:
        return const Color(0xFF38BDF8);
      case WellnessSourceType.healthConnect:
        return const Color(0xFF22C55E);
      case WellnessSourceType.garmin:
        return const Color(0xFFF97316);
      case WellnessSourceType.coros:
        return const Color(0xFF8B5CF6);
      case WellnessSourceType.manual:
        return const Color(0xFFF59E0B);
    }
  }

  IconData _sourceIcon(WellnessSourceType type) {
    switch (type) {
      case WellnessSourceType.appleHealth:
        return Icons.favorite_rounded;
      case WellnessSourceType.healthConnect:
        return Icons.health_and_safety_rounded;
      case WellnessSourceType.garmin:
        return Icons.watch_rounded;
      case WellnessSourceType.coros:
        return Icons.route_rounded;
      case WellnessSourceType.manual:
        return Icons.edit_note_rounded;
    }
  }
}
