import '../widgets/common/apple_metric_score_card.dart';
import '../widgets/command_center/command_screen_chrome.dart';
import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../widgets/common/cyra_snack_bar.dart';
import 'package:flutter/rendering.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../localization/app_strings.dart';
import '../models/native_surface_export_models.dart';
import '../models/user_profile.dart';
import '../models/widget_studio_models.dart';
import '../services/haptic_service.dart';
import '../services/native_surface_export_service.dart';
import '../services/preferences/unit_preferences_service.dart';
import '../services/widget_studio_service.dart';
import '../widgets/cyra/cyra.dart';

class WidgetStudioScreen extends StatefulWidget {
  const WidgetStudioScreen({super.key, required this.profile});

  final UserProfile profile;

  @override
  State<WidgetStudioScreen> createState() => _WidgetStudioScreenState();
}

class _WidgetStudioScreenState extends State<WidgetStudioScreen> {
  final WidgetStudioService _service = WidgetStudioService();
  final NativeSurfaceExportService _nativeExportService =
      NativeSurfaceExportService();
  final Map<String, GlobalKey> _creatorBoundaryKeys = <String, GlobalKey>{};
  final Map<String, CreatorExportSurface> _customizedCreatorExports =
      <String, CreatorExportSurface>{};

  WidgetStudioSnapshot? _snapshot;
  NativeSurfaceExportStatus? _exportStatus;
  bool _isLoading = true;
  String? _sharingCreatorId;

  // iOS Lockscreen Live Activity Simulation States
  String _selectedLiveActivityTemplate = 'circadian_countdown';
  bool _isSyncingLiveActivity = false;
  double _syncProgress = 0.0;
  final ValueNotifier<double> _syncProgressNotifier = ValueNotifier<double>(
    0.0,
  );
  Timer? _liveActivitySyncTimer;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _liveActivitySyncTimer?.cancel();
    _syncProgressNotifier.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _isLoading = true);
    try {
      final snapshot = await _service.build(profile: widget.profile);
      final exportStatus = await _nativeExportService.readStatus();
      if (!mounted) return;
      setState(() {
        _snapshot = snapshot;
        _exportStatus = exportStatus;
        _isLoading = false;
      });
    } catch (e, stack) {
      debugPrint('WidgetStudioScreen load error: $e\n$stack');
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final snapshot = _snapshot;
    final accent = _accentFor(snapshot?.studioScore ?? 0);

    if (_isLoading) {
      return const CyraScaffold(
        body: SafeArea(child: CyraSkeletonList(count: 5)),
      );
    }

    return CyraScaffold(
      routeTitle: 'Widget Studio',
      onRefresh: _load,
      body: CustomScrollView(
        physics: AppMotion.bouncingScroll,
        slivers: [
          CyraSliverNavigationBar(
            largeTitle: 'Widget Studio'.tr(),
            eyebrow: 'LOCK SCREEN & ISLAND'.tr(),
            accent: accent,
            onRefresh: _load,
            actions: [
              IconButton(
                tooltip: 'Export'.tr(),
                icon: const Icon(
                  Icons.ios_share_rounded,
                  color: AppTheme.shellText,
                ),
                onPressed: _exportNativeSurfaces,
              ),
              IconButton(
                tooltip: 'Create'.tr(),
                icon: const Icon(
                  Icons.add_circle_outline_rounded,
                  color: AppTheme.shellText,
                ),
                onPressed: _openComposer,
              ),
              const SizedBox(width: 4),
            ],
          ),
          CupertinoSliverRefreshControl(onRefresh: _load),
          SliverPadding(
            padding: EdgeInsets.fromLTRB(
              16,
              12,
              16,
              40 + MediaQuery.paddingOf(context).bottom,
            ),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                if (snapshot != null) ...[
                  _buildHero(snapshot, accent),
                  const SizedBox(height: 18),
                  _buildMetrics(snapshot),
                  const SizedBox(height: 18),
                  _buildNativeExport(snapshot),
                  const SizedBox(height: 18),
                  _buildLiveActivityShowcase(),
                  const SizedBox(height: 18),
                  _buildCreatorMode(snapshot),
                  const SizedBox(height: 18),
                  _buildPresets(snapshot),
                ],
              ]),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHero(WidgetStudioSnapshot snapshot, Color accent) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        color: AppTheme.shellSurface,
        border: Border.all(color: AppTheme.shellBorder, width: 0.9),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 3),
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
                  'Surfaces that show the right thing first.'.tr(),
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    color: AppTheme.shellText,
                    fontWeight: FontWeight.w900,
                    height: 1.08,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  snapshot.studioSummary,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: AppTheme.shellMuted,
                    height: 1.46,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 16),
          AppleScoreOrb(
            score: snapshot.studioScore,
            label: snapshot.studioLabel,
            accent: accent,
            size: 118,
          ),
        ],
      ),
    );
  }

  Widget _buildMetrics(WidgetStudioSnapshot snapshot) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader(
          'Surface system signals',
          'This is what makes the layer better than normal widgets: it is built around decision priority, not around mirroring app chrome.',
        ),
        const SizedBox(height: 12),
        ...snapshot.metrics.map(
          (metric) => Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppTheme.shellSurface,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: metric.accent.withValues(alpha: 0.25)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      metric.label,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        color: AppTheme.shellText,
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
                  '${metric.value} ${metric.unit}',
                  style: const TextStyle(
                    color: AppTheme.shellText,
                    fontWeight: FontWeight.w900,
                    fontSize: 28,
                    fontFeatures: <ui.FontFeature>[
                      ui.FontFeature.tabularFigures(),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: LinearProgressIndicator(
                    value: metric.progress.clamp(0.0, 1.0),
                    minHeight: 8,
                    color: metric.accent,
                    backgroundColor: AppTheme.progressTrackColor,
                    semanticsLabel: metric.label,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  metric.summary,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: AppTheme.shellMuted,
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

  Widget _buildNativeExport(WidgetStudioSnapshot snapshot) {
    final status = _exportStatus;
    final exportReady =
        status?.exportedSurfaceCount == snapshot.presets.length &&
        snapshot.presets.isNotEmpty;
    final accent = exportReady
        ? const Color(0xFF22C55E)
        : const Color(0xFF38BDF8);
    final storageLabel = switch (status?.storageMode) {
      'app_group' => 'App Group ready',
      'standard_defaults' => 'Local defaults fallback',
      _ => 'Waiting for first export',
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader(
          'Native surface export',
          'This layer turns surface presets into widget-ready payloads for iOS storage, so the system is prepared for native widgets and watch surfaces instead of stopping at mock previews.',
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: AppTheme.shellSurface,
            borderRadius: BorderRadius.circular(26),
            border: Border.all(color: accent.withValues(alpha: 0.25)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Surface payload bridge'.tr(),
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(
                                color: AppTheme.shellText,
                                fontWeight: FontWeight.w900,
                              ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          status?.summary ??
                              'Export the current surface logic to native storage and make the widget layer operationally ready.'
                                  .tr(),
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(
                                color: AppTheme.shellMuted,
                                height: 1.45,
                              ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  FilledButton.icon(
                    onPressed: () {
                      HapticService.selection();
                      _exportNativeSurfaces();
                    },
                    icon: const Icon(Icons.cloud_upload_rounded),
                    label: Text('Push payload'.tr()),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  _signalPill(
                    label: 'Storage',
                    value: storageLabel.tr(),
                    accent: accent,
                  ),
                  _signalPill(
                    label: 'Exported',
                    value: '{exported}/{total} surfaces'.trWith({
                      'exported': status?.exportedSurfaceCount ?? 0,
                      'total': snapshot.presets.length,
                    }),
                    accent: const Color(0xFF38BDF8),
                  ),
                  _signalPill(
                    label: 'Last sync',
                    value: _formatExportTime(status?.lastExportedAt),
                    accent: const Color(0xFFF59E0B),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildLiveActivityShowcase() {
    const Color neonCyan = Color(0xFF0A84FF);

    // Define templates content
    String mainTitle = '';
    String mainMetric = '';
    String subText = '';
    IconData icon = Icons.timer_rounded;
    Color liveColor = neonCyan;

    switch (_selectedLiveActivityTemplate) {
      case 'circadian_countdown':
        mainTitle = 'CIRCADIAN WINDOW (LIGHT WINDOW)'.tr(context);
        mainMetric = 'Light window in 42 min'.tr(context);
        subText = 'Jet lag optimization • Bright light exposure recommended'.tr(
          context,
        );
        icon = Icons.wb_sunny_rounded;
        liveColor = const Color(0xFFFF9F0A);
        break;
      case 'ghost_pacer':
        final units = UnitPreferencesService.instance;
        final lead = units.isImperial ? '+40.7 ft' : '+12.4 m';
        final paceA = units.formatPaceSecondsPerKm(258);
        final paceB = units.formatPaceSecondsPerKm(261);
        final target = units.formatDistance(5.0, decimals: 1);
        mainTitle = 'GHOST PACER (RIVAL SIM)';
        mainMetric = '{lead} ahead of rival'
            .tr(context)
            .replaceAll('{lead}', lead);
        subText = 'Pace: {paceA} vs {paceB} • Route target: {target}'
            .tr(context)
            .replaceAll('{paceA}', paceA)
            .replaceAll('{paceB}', paceB)
            .replaceAll('{target}', target);
        icon = Icons.directions_run_rounded;
        liveColor = const Color(0xFF0A84FF);
        break;
      case 'siege_radar':
        mainTitle = 'TACTICAL SIEGE RADAR';
        mainMetric = 'Stromovka: Guild holds 74%'.tr(context);
        subText = 'Zone 3 • Active runners: 12 live • Dividends +2450'.tr(
          context,
        );
        icon = Icons.radar_rounded;
        liveColor = const Color(0xFFBF5AF2);
        break;
      case 'glucose_cgm_trend':
        mainTitle = 'LINGO CGM GLUCOSE TREND';
        mainMetric = '5.6 mmol/l ↗';
        subText = 'Glucose stability: 98% • Biochemical Fusion active'.tr(
          context,
        );
        icon = Icons.biotech_rounded;
        liveColor = const Color(0xFFFF453A);
        break;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader(
          'Native Live Activity on Lock Screen (iOS Lockscreen)'.tr(context),
          'Live Activity simulator for the Lock Screen. Pick a template, adjust parameters, and sync it with your system via the export payload bridge.'
              .tr(context),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            color: AppTheme.shellSurface,
            border: Border.all(color: AppTheme.shellBorder, width: 0.9),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 1. Selector Bar
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: CyraSelectorGroup.tabBar(
                  child: Row(
                    children: [
                      _buildTemplateTab(
                        'circadian_countdown',
                        'Jet Lag okno',
                        Icons.wb_sunny_rounded,
                        const Color(0xFFFF9F0A),
                      ),
                      _buildTemplateTab(
                        'ghost_pacer',
                        'Ghost Pacer',
                        Icons.directions_run_rounded,
                        const Color(0xFF0A84FF),
                      ),
                      _buildTemplateTab(
                        'siege_radar',
                        'Siege Radar',
                        Icons.radar_rounded,
                        const Color(0xFFBF5AF2),
                      ),
                      _buildTemplateTab(
                        'glucose_cgm_trend',
                        'CGM Trend',
                        Icons.biotech_rounded,
                        const Color(0xFFFF453A),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 18),

              // 2. Mock iOS Lockscreen Mockups Container
              Container(
                height: 195,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(24),
                  gradient: const RadialGradient(
                    center: Alignment.topLeft,
                    radius: 1.3,
                    colors: [Color(0xFF1E1E38), Color(0xFF070A13)],
                  ),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.06),
                  ),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(24),
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.black.withValues(alpha: 0.25),
                          const Color(0xFF050811).withValues(alpha: 0.85),
                        ],
                      ),
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Clock time representing iOS lockscreen
                        Column(
                          children: [
                            Text(
                              'MONDAY, JUNE 1'.tr(context),
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 9,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 1.0,
                              ),
                            ),
                            const SizedBox(height: 2),
                            const Text(
                              '17:42',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 36,
                                fontWeight: FontWeight.w100,
                                letterSpacing: 0.5,
                                height: 1.0,
                              ),
                            ),
                          ],
                        ),

                        // Live Activity glassmorphic card (Apple style)
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.72),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.14),
                              width: 0.8,
                            ),
                          ),
                          child: Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: liveColor.withValues(alpha: 0.15),
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: liveColor.withValues(alpha: 0.3),
                                  ),
                                ),
                                child: Icon(icon, color: liveColor, size: 20),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text(
                                          mainTitle,
                                          style: TextStyle(
                                            color: liveColor,
                                            fontSize: 8,
                                            fontWeight: FontWeight.w900,
                                            letterSpacing: 0.8,
                                          ),
                                        ),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 5,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: liveColor,
                                            borderRadius: BorderRadius.circular(
                                              4,
                                            ),
                                          ),
                                          child: Text(
                                            'LIVE'.tr(),
                                            style: const TextStyle(
                                              color: Colors.black,
                                              fontSize: 7,
                                              fontWeight: FontWeight.w900,
                                              letterSpacing: 0.5,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      mainMetric,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 14,
                                        fontWeight: FontWeight.w900,
                                        fontFeatures: [
                                          ui.FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      subText,
                                      style: TextStyle(
                                        color: Colors.white.withValues(
                                          alpha: 0.65,
                                        ),
                                        fontSize: 10,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // 3. Actions & Sync Status indicator
              if (_isSyncingLiveActivity) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: neonCyan.withValues(alpha: 0.06),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: neonCyan.withValues(alpha: 0.2)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          SizedBox(
                            width: 14,
                            height: 14,
                            child: Semantics(
                              liveRegion: true,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: neonCyan,
                                semanticsLabel: 'Updating widget preview',
                              ),
                            ),
                          ),
                          SizedBox(width: 10),
                          Text(
                            'Synchronizace Live Activity s OS...'.tr(),
                            style: TextStyle(
                              color: neonCyan,
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      ValueListenableBuilder<double>(
                        valueListenable: _syncProgressNotifier,
                        builder: (context, progress, _) =>
                            LinearProgressIndicator(
                              value: progress,
                              color: neonCyan,
                              backgroundColor: AppTheme.progressTrackColor,
                              minHeight: 4,
                              semanticsLabel: 'Live Activity sync progress'
                                  .tr(),
                            ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
              ],

              ElevatedButton.icon(
                style: AppTheme.elevatedButtonStyleFor(
                  _isSyncingLiveActivity ? AppTheme.shellBorder : neonCyan,
                  minimumSize: const Size.fromHeight(48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  elevation: 4,
                ),
                onPressed: _isSyncingLiveActivity
                    ? null
                    : _pushLiveActivityToOS,
                icon: const Icon(Icons.sync_rounded),
                label: Text(
                  'PUSH LIVE ACTIVITY TO OS'.tr(),
                  style: TextStyle(
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.8,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  void _pushLiveActivityToOS() {
    const Color neonGreen = Color(0xFF39FF14);

    if (_isSyncingLiveActivity) return;
    HapticService.selection();

    _liveActivitySyncTimer?.cancel();
    _syncProgress = 0.0;
    _syncProgressNotifier.value = 0.0;
    setState(() {
      _isSyncingLiveActivity = true;
    });

    _liveActivitySyncTimer = Timer.periodic(const Duration(milliseconds: 150), (
      timer,
    ) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      _syncProgress = (_syncProgress + 0.1).clamp(0.0, 1.0);
      _syncProgressNotifier.value = _syncProgress;
      if (_syncProgress >= 1.0) {
        timer.cancel();
        setState(() {
          _isSyncingLiveActivity = false;

          HapticService.success();
          // Trigger the standard export payload bridge logic
          unawaited(_exportNativeSurfaces());

          ScaffoldMessenger.of(context).showSnackBar(
            CyraSnackBar.build(
              backgroundColor: neonGreen,
              message:
                  '⚡ Sync complete! Template {template} exported to native Live Activities.'
                      .tr(context)
                      .replaceAll(
                        '{template}',
                        _selectedLiveActivityTemplate.toUpperCase(),
                      ),
              textStyle: const TextStyle(fontWeight: FontWeight.bold),
            ),
          );
        });
      }
    });
  }

  Widget _buildTemplateTab(
    String templateId,
    String label,
    IconData icon,
    Color color,
  ) {
    final active = _selectedLiveActivityTemplate == templateId;
    return Padding(
      padding: const EdgeInsets.only(right: 8.0),
      child: CyraFocusableTap(
        useMaterialInk: true,
        selected: active,
        onTap: () {
          HapticService.selection();
          setState(() {
            _selectedLiveActivityTemplate = templateId;
          });
        },
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: active
                ? color.withValues(alpha: 0.14)
                : AppTheme.shellBackground,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: active
                  ? color.withValues(alpha: 0.5)
                  : AppTheme.shellBorder,
              width: active ? 1.5 : 1.0,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: active ? color : AppTheme.shellText, size: 14),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  color: active ? color : AppTheme.shellText,
                  fontWeight: FontWeight.bold,
                  fontSize: 10,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPresets(WidgetStudioSnapshot snapshot) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader(
          'Surface presets',
          'Each preset is a previewable surface logic, not just a style tile. The value is in what signal gets promoted onto limited space.',
        ),
        const SizedBox(height: 12),
        ...snapshot.presets.map(
          (preset) => Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppTheme.shellSurface,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: preset.accent.withValues(alpha: 0.25)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _surfacePreview(preset),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              preset.title,
                              style: Theme.of(context).textTheme.titleMedium
                                  ?.copyWith(
                                    color: AppTheme.shellText,
                                    fontWeight: FontWeight.w800,
                                  ),
                            ),
                          ),
                          Text(
                            preset.priorityLabel,
                            style: TextStyle(
                              color: preset.accent,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        preset.family.label,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: AppTheme.shellMuted,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        preset.summary,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: AppTheme.shellMuted,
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

  Widget _buildCreatorMode(WidgetStudioSnapshot snapshot) {
    final exports = snapshot.creatorExports.map((e) {
      return _customizedCreatorExports[e.id] ?? e;
    }).toList();
    if (exports.isEmpty) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader(
          'Creator mode exports',
          'This is now a real creator workflow: render-ready athlete cards with direct share/export actions for IG and TikTok-native surfaces.',
        ),
        const SizedBox(height: 12),
        ...exports.map(
          (creator) => Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppTheme.shellSurface,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: creator.accent.withValues(alpha: 0.25)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            creator.title,
                            style: Theme.of(context).textTheme.titleMedium
                                ?.copyWith(
                                  color: AppTheme.shellText,
                                  fontWeight: FontWeight.w800,
                                ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            creator.family.label,
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(
                                  color: creator.accent,
                                  fontWeight: FontWeight.w800,
                                ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            creator.caption,
                            style: Theme.of(context).textTheme.bodyMedium
                                ?.copyWith(
                                  color: AppTheme.shellMuted,
                                  height: 1.45,
                                ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 14),
                    RepaintBoundary(
                      key: _boundaryKeyFor(creator.id),
                      child: _creatorSurfacePreview(creator),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    _signalPill(
                      label: 'Headline',
                      value: creator.headline,
                      accent: creator.accent,
                    ),
                    _signalPill(
                      label: 'Primary',
                      value: creator.primaryMetric,
                      accent: const Color(0xFF38BDF8),
                    ),
                    _signalPill(
                      label: 'Next move',
                      value: creator.nextAction,
                      accent: const Color(0xFFF59E0B),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    FilledButton.icon(
                      onPressed: _sharingCreatorId == creator.id
                          ? null
                          : () {
                              HapticService.selection();
                              _shareCreatorSurface(creator);
                            },
                      icon: _sharingCreatorId == creator.id
                          ? SizedBox(
                              width: 16,
                              height: 16,
                              child: Semantics(
                                liveRegion: true,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                  semanticsLabel: 'Exporting widget',
                                ),
                              ),
                            )
                          : const Icon(Icons.ios_share_rounded),
                      label: Text(
                        (_sharingCreatorId == creator.id
                                ? 'Preparing export...'
                                : 'Share creator surface')
                            .tr(),
                      ),
                    ),
                    ElevatedButton.icon(
                      onPressed: _sharingCreatorId == creator.id
                          ? null
                          : () {
                              HapticService.selection();
                              _exportAsPng(creator);
                            },
                      icon: _sharingCreatorId == creator.id
                          ? SizedBox(
                              width: 16,
                              height: 16,
                              child: Semantics(
                                liveRegion: true,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: AppTheme.onSurfaceForBackground(
                                    const Color(0xFFE1306C),
                                  ),
                                  semanticsLabel: 'Exporting widget',
                                ),
                              ),
                            )
                          : const Icon(Icons.camera_alt_outlined),
                      label: Text(
                        _sharingCreatorId == creator.id
                            ? 'Preparing...'.tr()
                            : 'Instagram Story'.tr(),
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      style: AppTheme.elevatedButtonStyleFor(
                        const Color(0xFFE1306C),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed: () {
                        HapticService.selection();
                        _openCreatorComposer(creator);
                      },
                      icon: const Icon(Icons.edit_note_rounded),
                      label: Text('Customize'.tr()),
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

  Future<void> _openCreatorComposer(CreatorExportSurface creator) async {
    final titleController = TextEditingController(text: creator.title);
    final headlineController = TextEditingController(text: creator.headline);
    final primaryController = TextEditingController(
      text: creator.primaryMetric,
    );
    final secondaryController = TextEditingController(
      text: creator.secondaryMetric,
    );
    final narrativeController = TextEditingController(text: creator.narrative);
    final nextActionController = TextEditingController(
      text: creator.nextAction,
    );
    final captionController = TextEditingController(text: creator.caption);
    SurfaceFamily family = creator.family;
    Color themeColor = creator.accent;
    CreatorCardTheme cardTheme = creator.theme;
    final sheetBoundaryKey = GlobalKey();
    bool isSharingFromSheet = false;
    final previewTick = ValueNotifier<int>(0);
    final controllers = [
      titleController,
      headlineController,
      primaryController,
      secondaryController,
      narrativeController,
      nextActionController,
      captionController,
    ];
    void notifyPreview() => previewTick.value++;
    for (final c in controllers) {
      c.addListener(notifyPreview);
    }
    bool disposed = false;
    bool ownedBySheet = false;
    void disposeResources() {
      if (disposed) return;
      disposed = true;
      for (final c in controllers) {
        c.removeListener(notifyPreview);
        c.dispose();
      }
      previewTick.dispose();
    }

    try {
      await showCyraModalBottomSheet<void>(
        context: context,
        semanticLabel: titleController.text.trim().isNotEmpty
            ? titleController.text.trim()
            : 'Live Glassmorphic Editor'.tr(context),
        isScrollControlled: true,
        backgroundColor: AppTheme.shellSurface,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        builder: (context) {
          ownedBySheet = true;
          return _ModalResourceOwner(
            onDispose: disposeResources,
            child: StatefulBuilder(
              builder: (context, setSheetState) {
                return ValueListenableBuilder<int>(
                  valueListenable: previewTick,
                  builder: (context, _, _) {
                    final previewCreator = CreatorExportSurface(
                      id: creator.id,
                      title: titleController.text,
                      family: family,
                      headline: headlineController.text,
                      primaryMetric: primaryController.text,
                      secondaryMetric: secondaryController.text,
                      narrative: narrativeController.text,
                      nextAction: nextActionController.text,
                      caption: captionController.text,
                      accent: themeColor,
                      theme: cardTheme,
                    );

                    return AccessibleDraggableSheet(
                      showCloseButton: false,
                      initialChildSize: 0.85,
                      minChildSize: 0.6,
                      maxChildSize: 0.95,
                      expand: false,
                      builder: (context, scrollController) {
                        return SingleChildScrollView(
                          controller: scrollController,
                          padding: EdgeInsets.only(
                            left: 20,
                            right: 20,
                            top: 16,
                            bottom:
                                24 + MediaQuery.of(context).viewInsets.bottom,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Semantics(
                                    header: true,
                                    headingLevel: 2,
                                    child: Text(
                                      'Edit card details'.tr(),
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleLarge
                                          ?.copyWith(
                                            color: AppTheme.shellText,
                                            fontWeight: FontWeight.w900,
                                          ),
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: 'Close'.tr(),
                                    icon: const Icon(
                                      Icons.close,
                                      color: AppTheme.shellMuted,
                                    ),
                                    onPressed: () =>
                                        Navigator.of(context).pop(),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 14),

                              Center(
                                child: RepaintBoundary(
                                  key: sheetBoundaryKey,
                                  child: _creatorSurfacePreview(previewCreator),
                                ),
                              ),
                              const SizedBox(height: 20),

                              _field(titleController, 'Title'.tr()),
                              const SizedBox(height: 12),
                              _field(
                                headlineController,
                                'Headline / Title'.tr(),
                              ),
                              const SizedBox(height: 12),
                              _field(primaryController, 'Primary metric'.tr()),
                              const SizedBox(height: 12),
                              _field(
                                secondaryController,
                                'Secondary metric'.tr(),
                              ),
                              const SizedBox(height: 12),
                              _field(
                                narrativeController,
                                'Narrative / Body'.tr(),
                              ),
                              const SizedBox(height: 12),
                              _field(nextActionController, 'Next Action'.tr()),
                              const SizedBox(height: 12),
                              _field(captionController, 'Caption'.tr()),
                              const SizedBox(height: 16),

                              Text(
                                'Platform / Layout'.tr().toUpperCase(),
                                style: const TextStyle(
                                  color: AppTheme.shellMuted,
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 8),
                              DropdownButtonFormField<SurfaceFamily>(
                                initialValue: family,
                                dropdownColor: AppTheme.shellSurface,
                                style: const TextStyle(
                                  color: AppTheme.shellText,
                                ),
                                decoration: _decoration(
                                  'Platform / Layout'.tr(),
                                ),
                                items:
                                    [
                                          SurfaceFamily.instagramStory,
                                          SurfaceFamily.instagramPortrait,
                                          SurfaceFamily.tiktokVertical,
                                          SurfaceFamily.communityProof,
                                        ]
                                        .map(
                                          (item) => DropdownMenuItem(
                                            value: item,
                                            child: Text(item.label),
                                          ),
                                        )
                                        .toList(growable: false),
                                onChanged: (value) {
                                  if (value == null) return;
                                  HapticService.selection();
                                  setSheetState(() => family = value);
                                },
                              ),
                              const SizedBox(height: 16),

                              Text(
                                'Card Theme'.tr().toUpperCase(),
                                style: const TextStyle(
                                  color: AppTheme.shellMuted,
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 8),
                              DropdownButtonFormField<CreatorCardTheme>(
                                initialValue: cardTheme,
                                dropdownColor: AppTheme.shellSurface,
                                style: const TextStyle(
                                  color: AppTheme.shellText,
                                ),
                                decoration: _decoration('Card Theme'.tr()),
                                items:
                                    [
                                          CreatorCardTheme.classic,
                                          CreatorCardTheme.cyberpunk,
                                          CreatorCardTheme.darkNeon,
                                          CreatorCardTheme.minimalist,
                                        ]
                                        .map((item) {
                                          final label = switch (item) {
                                            CreatorCardTheme.classic =>
                                              'Classic'.tr(),
                                            CreatorCardTheme.cyberpunk =>
                                              'Cyberpunk'.tr(),
                                            CreatorCardTheme.darkNeon =>
                                              'Dark Neon'.tr(),
                                            CreatorCardTheme.minimalist =>
                                              'Minimalist'.tr(),
                                          };
                                          return DropdownMenuItem(
                                            value: item,
                                            child: Text(label),
                                          );
                                        })
                                        .toList(growable: false),
                                onChanged: (value) {
                                  if (value == null) return;
                                  HapticService.selection();
                                  setSheetState(() => cardTheme = value);
                                },
                              ),
                              const SizedBox(height: 16),

                              Text(
                                'Accent Color'.tr().toUpperCase(),
                                style: const TextStyle(
                                  color: AppTheme.shellMuted,
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 10),
                              CyraSelectorGroup.radio(
                                child: Row(
                                  children:
                                      [
                                        const Color(0xFF38BDF8),
                                        const Color(0xFFEF4444),
                                        const Color(0xFFFFB703),
                                        const Color(0xFF10B981),
                                        const Color(0xFFA855F7),
                                      ].map((color) {
                                        final isSelected = themeColor == color;
                                        return Padding(
                                          padding: const EdgeInsets.only(
                                            right: 12,
                                          ),
                                          child: CyraFocusableTap(
                                            semanticLabel:
                                                'Theme color #${color.toARGB32().toRadixString(16).padLeft(8, '0').substring(2).toUpperCase()}',
                                            selected: isSelected,
                                            excludeSemantics: true,
                                            onTap: () {
                                              HapticService.selection();
                                              setSheetState(
                                                () => themeColor = color,
                                              );
                                            },
                                            child: Container(
                                              width: 32,
                                              height: 32,
                                              decoration: BoxDecoration(
                                                shape: BoxShape.circle,
                                                color: color,
                                                border: isSelected
                                                    ? Border.all(
                                                        color:
                                                            AppTheme.shellText,
                                                        width: 2.5,
                                                      )
                                                    : null,
                                              ),
                                            ),
                                          ),
                                        );
                                      }).toList(),
                                ),
                              ),
                              const SizedBox(height: 24),

                              Row(
                                children: [
                                  Expanded(
                                    child: OutlinedButton.icon(
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: AppTheme.shellText,
                                        side: const BorderSide(
                                          color: AppTheme
                                              .outlinedButtonBorderColor,
                                        ),
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 14,
                                        ),
                                      ).withFocusRingSide(),
                                      onPressed: isSharingFromSheet
                                          ? null
                                          : () async {
                                              HapticService.selection();
                                              setSheetState(
                                                () => isSharingFromSheet = true,
                                              );
                                              try {
                                                final bytes =
                                                    await _captureBoundaryBytes(
                                                      sheetBoundaryKey,
                                                    );
                                                final fileName =
                                                    '${previewCreator.title.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-')}-${previewCreator.family.name}.png';
                                                await SharePlus.instance.share(
                                                  ShareParams(
                                                    files: <XFile>[
                                                      XFile.fromData(
                                                        bytes,
                                                        mimeType: 'image/png',
                                                        name: fileName,
                                                      ),
                                                    ],
                                                    fileNameOverrides: <String>[
                                                      fileName,
                                                    ],
                                                    subject:
                                                        previewCreator.title,
                                                    text:
                                                        previewCreator.caption,
                                                  ),
                                                );
                                              } catch (error) {
                                                if (context.mounted) {
                                                  ScaffoldMessenger.of(
                                                    context,
                                                  ).showSnackBar(
                                                    SnackBar(
                                                      content: Text(
                                                        'Creator export failed: {error}'
                                                            .trWith({
                                                              'error': error,
                                                            }),
                                                      ),
                                                    ),
                                                  );
                                                }
                                              } finally {
                                                setSheetState(
                                                  () => isSharingFromSheet =
                                                      false,
                                                );
                                              }
                                            },
                                      icon: isSharingFromSheet
                                          ? SizedBox(
                                              width: 16,
                                              height: 16,
                                              child: Semantics(
                                                liveRegion: true,
                                                child: CircularProgressIndicator(
                                                  strokeWidth: 2,
                                                  color: AppTheme.shellText,
                                                  semanticsLabel:
                                                      'Sharing widget image',
                                                ),
                                              ),
                                            )
                                          : const Icon(Icons.share_rounded),
                                      label: Text('Share customized PNG'.tr()),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: FilledButton(
                                      style: FilledButton.styleFrom(
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 14,
                                        ),
                                      ),
                                      onPressed: () {
                                        HapticService.success();
                                        setState(() {
                                          _customizedCreatorExports[creator
                                                  .id] =
                                              previewCreator;
                                        });
                                        Navigator.of(context).pop();
                                      },
                                      child: Text('Save changes'.tr()),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        );
                      },
                    );
                  },
                );
              },
            ),
          );
        },
      );
    } finally {
      if (!ownedBySheet) {
        disposeResources();
      }
    }
  }

  Widget _creatorSurfacePreview(CreatorExportSurface creator) {
    final size = switch (creator.family) {
      SurfaceFamily.instagramStory => const Size(162, 288),
      SurfaceFamily.instagramPortrait => const Size(162, 210),
      SurfaceFamily.tiktokVertical => const Size(162, 312),
      SurfaceFamily.communityProof => const Size(188, 188),
      _ => const Size(162, 220),
    };
    final isSmall = size.height <= 210;

    // Design properties based on theme
    final decoration = switch (creator.theme) {
      CreatorCardTheme.cyberpunk => BoxDecoration(
        color: const Color(0xFF0F0C1B),
        border: Border.all(color: const Color(0xFFFF007F), width: 2.0),
        borderRadius: BorderRadius.circular(4.0),
      ),
      CreatorCardTheme.darkNeon => BoxDecoration(
        color: const Color(0xFF05050A),
        border: Border.all(color: creator.accent, width: 1.5),
        borderRadius: BorderRadius.circular(isSmall ? 18 : 26),
        boxShadow: [
          BoxShadow(
            color: creator.accent.withValues(alpha: 0.35),
            blurRadius: 12,
            spreadRadius: 1,
          ),
        ],
      ),
      CreatorCardTheme.minimalist => BoxDecoration(
        color: const Color(0xFFF8F9FA),
        border: Border.all(color: const Color(0xFF000000), width: 1.5),
        borderRadius: BorderRadius.circular(4.0),
      ),
      CreatorCardTheme.classic => BoxDecoration(
        borderRadius: BorderRadius.circular(isSmall ? 18 : 26),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            creator.accent.withValues(alpha: 0.34),
            const Color(0xFF0B1420),
            const Color(0xFF050A10),
          ],
        ),
        border: Border.all(color: creator.accent.withValues(alpha: 0.30)),
      ),
    };

    final textStyleLabel = switch (creator.theme) {
      CreatorCardTheme.cyberpunk => TextStyle(
        color: const Color(0xFFFFE600),
        fontSize: isSmall ? 8 : 10,
        fontWeight: FontWeight.w900,
        fontFamily: 'monospace',
        letterSpacing: 1.0,
      ),
      CreatorCardTheme.darkNeon => TextStyle(
        color: creator.accent,
        fontSize: isSmall ? 8 : 10,
        fontWeight: FontWeight.w900,
        letterSpacing: 0.8,
        shadows: [
          Shadow(color: creator.accent.withValues(alpha: 0.8), blurRadius: 4),
        ],
      ),
      CreatorCardTheme.minimalist => const TextStyle(
        color: Color(0xFF64748B),
        fontSize: 8,
        fontWeight: FontWeight.w800,
        letterSpacing: 1.5,
      ),
      CreatorCardTheme.classic => TextStyle(
        color: creator.accent,
        fontSize: isSmall ? 8 : 10,
        fontWeight: FontWeight.w900,
        letterSpacing: 0.8,
      ),
    };

    final textStyleHeadline = switch (creator.theme) {
      CreatorCardTheme.cyberpunk => TextStyle(
        color: Colors.white,
        fontSize: isSmall ? 11 : 13,
        fontWeight: FontWeight.w900,
        fontFamily: 'monospace',
        height: 1.1,
      ),
      CreatorCardTheme.darkNeon => TextStyle(
        color: Colors.white,
        fontSize: isSmall ? 12 : 14,
        fontWeight: FontWeight.w900,
        height: 1.0,
        shadows: [
          Shadow(color: creator.accent.withValues(alpha: 0.6), blurRadius: 6),
        ],
      ),
      CreatorCardTheme.minimalist => TextStyle(
        color: AppTheme.shellText,
        fontSize: isSmall ? 12 : 14,
        fontWeight: FontWeight.w300,
        letterSpacing: -0.5,
        height: 1.1,
      ),
      CreatorCardTheme.classic => TextStyle(
        color: Colors.white,
        fontSize: isSmall ? 12 : 14,
        fontWeight: FontWeight.w900,
        height: 1.0,
      ),
    };

    final metricBoxDecoration = switch (creator.theme) {
      CreatorCardTheme.cyberpunk => BoxDecoration(
        color: const Color(0xFFFFE600).withValues(alpha: 0.12),
        border: const Border(
          left: BorderSide(color: Color(0xFFFFE600), width: 3.0),
        ),
      ),
      CreatorCardTheme.darkNeon => BoxDecoration(
        color: creator.accent.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(isSmall ? 8 : 12),
        border: Border.all(color: creator.accent.withValues(alpha: 0.25)),
      ),
      CreatorCardTheme.minimalist => const BoxDecoration(
        border: Border(left: BorderSide(color: Color(0xFF000000), width: 1.5)),
      ),
      CreatorCardTheme.classic => BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(isSmall ? 8 : 12),
      ),
    };

    final textStyleMetricPrimary = switch (creator.theme) {
      CreatorCardTheme.cyberpunk => TextStyle(
        color: const Color(0xFFFFE600),
        fontWeight: FontWeight.w900,
        fontFamily: 'monospace',
        fontSize: isSmall ? 10 : 11,
        fontFeatures: const <ui.FontFeature>[ui.FontFeature.tabularFigures()],
      ),
      CreatorCardTheme.darkNeon => TextStyle(
        color: creator.accent,
        fontWeight: FontWeight.w900,
        fontSize: isSmall ? 11 : 12,
        fontFeatures: const <ui.FontFeature>[ui.FontFeature.tabularFigures()],
        shadows: [
          Shadow(color: creator.accent.withValues(alpha: 0.8), blurRadius: 4),
        ],
      ),
      CreatorCardTheme.minimalist => TextStyle(
        color: creator.accent,
        fontWeight: FontWeight.w700,
        fontSize: isSmall ? 11 : 12,
        fontFeatures: const <ui.FontFeature>[ui.FontFeature.tabularFigures()],
      ),
      CreatorCardTheme.classic => TextStyle(
        color: creator.accent,
        fontWeight: FontWeight.w900,
        fontSize: isSmall ? 11 : 12,
        fontFeatures: const <ui.FontFeature>[ui.FontFeature.tabularFigures()],
      ),
    };

    final textStyleMetricSecondary = switch (creator.theme) {
      CreatorCardTheme.cyberpunk => TextStyle(
        color: Colors.white70,
        fontWeight: FontWeight.w700,
        fontFamily: 'monospace',
        fontSize: isSmall ? 8 : 9,
      ),
      CreatorCardTheme.darkNeon => TextStyle(
        color: Colors.white.withValues(alpha: 0.88),
        fontWeight: FontWeight.w700,
        fontSize: isSmall ? 9 : 10,
      ),
      CreatorCardTheme.minimalist => const TextStyle(
        color: Color(0xFF334155),
        fontWeight: FontWeight.w500,
        fontSize: 8,
      ),
      CreatorCardTheme.classic => TextStyle(
        color: Colors.white.withValues(alpha: 0.88),
        fontWeight: FontWeight.w700,
        fontSize: isSmall ? 9 : 10,
      ),
    };

    final textStyleNarrative = switch (creator.theme) {
      CreatorCardTheme.cyberpunk => const TextStyle(
        color: Colors.white70,
        fontSize: 9,
        fontFamily: 'monospace',
        height: 1.2,
      ),
      CreatorCardTheme.darkNeon => TextStyle(
        color: Colors.white.withValues(alpha: 0.78),
        fontSize: 9.5,
        height: 1.25,
      ),
      CreatorCardTheme.minimalist => const TextStyle(
        color: Color(0xFF475569),
        fontSize: 9,
        height: 1.3,
      ),
      CreatorCardTheme.classic => TextStyle(
        color: Colors.white.withValues(alpha: 0.78),
        fontSize: 9.5,
        height: 1.25,
      ),
    };

    final nextActionBoxDecoration = switch (creator.theme) {
      CreatorCardTheme.cyberpunk => BoxDecoration(
        color: const Color(0xFFFF007F).withValues(alpha: 0.15),
        border: Border.all(color: const Color(0xFFFF007F), width: 1.0),
      ),
      CreatorCardTheme.darkNeon => BoxDecoration(
        color: creator.accent.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: creator.accent.withValues(alpha: 0.3)),
      ),
      CreatorCardTheme.minimalist => const BoxDecoration(
        color: Color(0xFFF1F5F9),
      ),
      CreatorCardTheme.classic => BoxDecoration(
        color: creator.accent.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
      ),
    };

    final textStyleNextAction = switch (creator.theme) {
      CreatorCardTheme.cyberpunk => const TextStyle(
        color: Color(0xFFFF007F),
        fontWeight: FontWeight.w700,
        fontFamily: 'monospace',
        fontSize: 8.5,
        height: 1.1,
      ),
      CreatorCardTheme.darkNeon => TextStyle(
        color: Colors.white.withValues(alpha: 0.92),
        fontWeight: FontWeight.w700,
        fontSize: 9,
        height: 1.2,
      ),
      CreatorCardTheme.minimalist => const TextStyle(
        color: AppTheme.shellText,
        fontWeight: FontWeight.w600,
        fontSize: 8.5,
        height: 1.2,
      ),
      CreatorCardTheme.classic => TextStyle(
        color: Colors.white.withValues(alpha: 0.92),
        fontWeight: FontWeight.w700,
        fontSize: 9,
        height: 1.2,
      ),
    };

    return Stack(
      children: [
        Container(
          width: size.width,
          height: size.height,
          padding: EdgeInsets.all(isSmall ? 8 : 12),
          decoration: decoration,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(creator.family.label.toUpperCase(), style: textStyleLabel),
              SizedBox(height: isSmall ? 4 : 6),
              Text(
                creator.headline,
                maxLines: creator.family == SurfaceFamily.communityProof
                    ? 2
                    : 2,
                overflow: TextOverflow.ellipsis,
                style: textStyleHeadline,
              ),
              SizedBox(height: isSmall ? 4 : 8),
              Container(
                padding: EdgeInsets.all(isSmall ? 6 : 8),
                decoration: metricBoxDecoration,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      creator.primaryMetric,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: textStyleMetricPrimary,
                    ),
                    SizedBox(height: isSmall ? 3 : 4),
                    Text(
                      creator.secondaryMetric,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: textStyleMetricSecondary,
                    ),
                  ],
                ),
              ),
              if (creator.family == SurfaceFamily.instagramStory ||
                  creator.family == SurfaceFamily.tiktokVertical) ...[
                const Spacer(),
                Text(
                  creator.narrative,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: textStyleNarrative,
                ),
                const SizedBox(height: 6),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(6),
                  decoration: nextActionBoxDecoration,
                  child: Text(
                    creator.nextAction,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: textStyleNextAction,
                  ),
                ),
              ] else ...[
                const Spacer(),
              ],
            ],
          ),
        ),
        if (creator.theme == CreatorCardTheme.cyberpunk)
          Positioned.fill(
            child: IgnorePointer(
              child: ExcludeSemantics(
                child: CustomPaint(
                  painter: CyberpunkGridPainter(color: creator.accent),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _surfacePreview(WidgetSurfacePreset preset) {
    final size = switch (preset.family) {
      SurfaceFamily.lockMini => const Size(88, 88),
      SurfaceFamily.homeStack => const Size(108, 128),
      SurfaceFamily.watchComplication => const Size(88, 88),
      SurfaceFamily.watchDock => const Size(118, 88),
      SurfaceFamily.instagramStory => const Size(100, 156),
      SurfaceFamily.instagramPortrait => const Size(100, 132),
      SurfaceFamily.tiktokVertical => const Size(100, 170),
      SurfaceFamily.communityProof => const Size(118, 118),
    };
    return Container(
      width: size.width,
      height: size.height,
      padding: EdgeInsets.all(size.height <= 88 ? 8 : 12),
      decoration: BoxDecoration(
        color: preset.accent.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: preset.accent.withValues(alpha: 0.24)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(
            child: Text(
              preset.primaryMetric,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: preset.accent,
                fontWeight: FontWeight.w900,
                fontSize: 12,
                fontFeatures: <ui.FontFeature>[ui.FontFeature.tabularFigures()],
              ),
            ),
          ),
          const SizedBox(height: 2),
          Flexible(
            child: Text(
              preset.secondaryMetric,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppTheme.shellText,
                fontWeight: FontWeight.w700,
                fontSize: 11,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _signalPill({
    required String label,
    required String value,
    required Color accent,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: accent.withValues(alpha: 0.22)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label.tr(),
            style: TextStyle(
              color: accent,
              fontWeight: FontWeight.w800,
              fontSize: 11,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: const TextStyle(
              color: AppTheme.shellText,
              fontWeight: FontWeight.w700,
              fontFeatures: <ui.FontFeature>[ui.FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openComposer() async {
    final titleController = TextEditingController();
    final primaryController = TextEditingController();
    final secondaryController = TextEditingController();
    String priority = 'Daily cockpit';
    SurfaceFamily family = SurfaceFamily.homeStack;

    // Sliders & Custom Styling
    double blurRadius = 15.0;
    double opacity = 0.16;
    double fontSize = 14.0;
    Color themeColor = const Color(0xFF38BDF8);
    final previewTick = ValueNotifier<int>(0);
    final controllers = [
      titleController,
      primaryController,
      secondaryController,
    ];
    void notifyPreview() => previewTick.value++;
    for (final c in controllers) {
      c.addListener(notifyPreview);
    }
    bool disposed = false;
    bool ownedBySheet = false;
    void disposeResources() {
      if (disposed) return;
      disposed = true;
      for (final c in controllers) {
        c.removeListener(notifyPreview);
        c.dispose();
      }
      previewTick.dispose();
    }

    try {
      await showCyraModalBottomSheet<void>(
        context: context,
        semanticLabel: 'Live Glassmorphic Editor'.tr(context),
        isScrollControlled: true,
        backgroundColor: AppTheme.shellSurface,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        builder: (context) {
          ownedBySheet = true;
          return _ModalResourceOwner(
            onDispose: disposeResources,
            child: StatefulBuilder(
              builder: (context, setSheetState) {
                return ValueListenableBuilder<int>(
                  valueListenable: previewTick,
                  builder: (context, _, _) {
                    return AccessibleDraggableSheet(
                      initialChildSize: 0.85,
                      minChildSize: 0.6,
                      maxChildSize: 0.95,
                      expand: false,
                      builder: (context, scrollController) {
                        return ListView(
                          controller: scrollController,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 16,
                          ),
                          children: [
                            Semantics(
                              header: true,
                              headingLevel: 2,
                              child: Text(
                                'Live Glassmorphic Editor'.tr(),
                                style: Theme.of(context).textTheme.titleLarge
                                    ?.copyWith(
                                      color: AppTheme.shellText,
                                      fontWeight: FontWeight.w900,
                                    ),
                              ),
                            ),
                            const SizedBox(height: 14),

                            // Live Premium Glassmorphic Preview
                            Center(
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(24),
                                child: Container(
                                  width: double.infinity,
                                  height: 140,
                                  padding: const EdgeInsets.all(18),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(24),
                                    color: themeColor.withValues(
                                      alpha: opacity,
                                    ),
                                    border: Border.all(
                                      color: themeColor.withValues(
                                        alpha: opacity * 2.5,
                                      ),
                                      width: 1.5,
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: themeColor.withValues(
                                          alpha: 0.14,
                                        ),
                                        blurRadius: blurRadius,
                                        spreadRadius: 1,
                                      ),
                                    ],
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                        children: [
                                          Text(
                                            family.label.toUpperCase(),
                                            style: TextStyle(
                                              color: themeColor,
                                              fontSize: 10,
                                              fontWeight: FontWeight.w900,
                                              letterSpacing: 1.0,
                                            ),
                                          ),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                              vertical: 4,
                                            ),
                                            decoration: BoxDecoration(
                                              color: themeColor.withValues(
                                                alpha: 0.16,
                                              ),
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                            ),
                                            child: Text(
                                              priority.toUpperCase(),
                                              style: TextStyle(
                                                color: themeColor,
                                                fontSize: 8,
                                                fontWeight: FontWeight.w900,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        primaryController.text.isEmpty
                                            ? 'RECOVERY: 84% READY'
                                            : primaryController.text,
                                        style: TextStyle(
                                          color: AppTheme.shellText,
                                          fontSize: fontSize,
                                          fontWeight: FontWeight.w900,
                                        ),
                                      ),
                                      Text(
                                        secondaryController.text.isEmpty
                                            ? 'Low fatigue • Optimal sleep'.tr(
                                                context,
                                              )
                                            : secondaryController.text,
                                        style: TextStyle(
                                          color: AppTheme.shellMuted,
                                          fontSize: fontSize * 0.8,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 20),

                            // Inputs
                            _field(titleController, 'Preset name'.tr()),
                            const SizedBox(height: 12),
                            DropdownButtonFormField<SurfaceFamily>(
                              initialValue: family,
                              dropdownColor: AppTheme.shellSurface,
                              style: const TextStyle(color: AppTheme.shellText),
                              decoration: _decoration('Surface type'.tr()),
                              items: SurfaceFamily.values
                                  .map(
                                    (item) => DropdownMenuItem(
                                      value: item,
                                      child: Text(item.label),
                                    ),
                                  )
                                  .toList(growable: false),
                              onChanged: (value) {
                                if (value == null) return;
                                HapticService.selection();
                                setSheetState(() => family = value);
                              },
                            ),
                            const SizedBox(height: 12),
                            _field(primaryController, 'Primary metric'.tr()),
                            const SizedBox(height: 12),
                            _field(secondaryController, 'Secondary label'.tr()),
                            const SizedBox(height: 12),
                            DropdownButtonFormField<String>(
                              initialValue: priority,
                              dropdownColor: AppTheme.shellSurface,
                              style: const TextStyle(color: AppTheme.shellText),
                              decoration: _decoration('Priority label'.tr()),
                              items: [
                                DropdownMenuItem(
                                  value: 'Daily cockpit',
                                  child: Text('Daily cockpit'.tr()),
                                ),
                                DropdownMenuItem(
                                  value: 'Wake first',
                                  child: Text('Wake first'.tr()),
                                ),
                                DropdownMenuItem(
                                  value: 'Glance first',
                                  child: Text('Glance first'.tr()),
                                ),
                                DropdownMenuItem(
                                  value: 'Protect first',
                                  child: Text('Protect first'.tr()),
                                ),
                              ],
                              onChanged: (value) {
                                if (value == null) return;
                                HapticService.selection();
                                setSheetState(() => priority = value);
                              },
                            ),
                            const SizedBox(height: 16),

                            // SLIDERS
                            Text(
                              'HALO BLUR (GLOW)'.tr(),
                              style: const TextStyle(
                                color: AppTheme.shellMuted,
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Semantics(
                              label: 'Halo blur',
                              child: Slider(
                                semanticFormatterCallback: (double v) =>
                                    '${v.round()} px',
                                value: blurRadius,
                                min: 5.0,
                                max: 30.0,
                                activeColor: themeColor,
                                onChanged: (val) =>
                                    setSheetState(() => blurRadius = val),
                              ),
                            ),
                            Text(
                              'GLASS OPACITY'.tr(),
                              style: const TextStyle(
                                color: AppTheme.shellMuted,
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Semantics(
                              label: 'Glass opacity',
                              child: Slider(
                                semanticFormatterCallback: (double v) =>
                                    v <= 1.0
                                    ? '${(v * 100).round()}%'
                                    : '${v.round()}%',
                                value: opacity,
                                min: 0.05,
                                max: 0.50,
                                activeColor: themeColor,
                                onChanged: (val) =>
                                    setSheetState(() => opacity = val),
                              ),
                            ),
                            Text(
                              'METRIC FONT SIZE'.tr(),
                              style: const TextStyle(
                                color: AppTheme.shellMuted,
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Semantics(
                              label: 'Metric font size',
                              child: Slider(
                                semanticFormatterCallback: (double v) =>
                                    '${v.round()} px',
                                value: fontSize,
                                min: 10.0,
                                max: 22.0,
                                activeColor: themeColor,
                                onChanged: (val) =>
                                    setSheetState(() => fontSize = val),
                              ),
                            ),
                            const SizedBox(height: 10),

                            // COLOR SECTOR
                            Text(
                              'THEME ACCENT COLOR'.tr(),
                              style: const TextStyle(
                                color: AppTheme.shellMuted,
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 10),
                            CyraSelectorGroup.radio(
                              child: Row(
                                children:
                                    [
                                      const Color(0xFF38BDF8),
                                      const Color(0xFFEF4444),
                                      const Color(0xFFFFB703),
                                      const Color(0xFF10B981),
                                      const Color(0xFFA855F7),
                                    ].map((color) {
                                      final isSelected = themeColor == color;
                                      return Padding(
                                        padding: const EdgeInsets.only(
                                          right: 12,
                                        ),
                                        child: CyraFocusableTap(
                                          semanticLabel:
                                              'Theme color #${color.toARGB32().toRadixString(16).padLeft(8, '0').substring(2).toUpperCase()}',
                                          selected: isSelected,
                                          excludeSemantics: true,
                                          onTap: () {
                                            HapticService.selection();
                                            setSheetState(
                                              () => themeColor = color,
                                            );
                                          },
                                          child: Container(
                                            width: 32,
                                            height: 32,
                                            decoration: BoxDecoration(
                                              shape: BoxShape.circle,
                                              color: color,
                                              border: isSelected
                                                  ? Border.all(
                                                      color: AppTheme.shellText,
                                                      width: 2.5,
                                                    )
                                                  : null,
                                            ),
                                          ),
                                        ),
                                      );
                                    }).toList(),
                              ),
                            ),
                            const SizedBox(height: 24),

                            SizedBox(
                              width: double.infinity,
                              child: FilledButton(
                                onPressed: () async {
                                  HapticService.success();
                                  final navigator = Navigator.of(context);
                                  final preset = WidgetSurfacePreset(
                                    id: 'preset_${DateTime.now().millisecondsSinceEpoch}',
                                    title: titleController.text.trim().isEmpty
                                        ? 'Custom surface'
                                        : titleController.text.trim(),
                                    family: family,
                                    primaryMetric:
                                        primaryController.text.trim().isEmpty
                                        ? 'Recovery edge'
                                        : primaryController.text.trim(),
                                    secondaryMetric:
                                        secondaryController.text.trim().isEmpty
                                        ? 'Open Command Deck'
                                        : secondaryController.text.trim(),
                                    summary:
                                        'A custom surface gives the app one more high-priority place to show the right signal before the user even opens the app.',
                                    priorityLabel: priority,
                                    accent: themeColor,
                                  );
                                  await _service.savePreset(
                                    preset,
                                    widget.profile,
                                  );
                                  if (!mounted) return;
                                  navigator.pop();
                                  await _load();
                                },
                                child: Text('Save surface preset'.tr()),
                              ),
                            ),
                          ],
                        );
                      },
                    );
                  },
                );
              },
            ),
          );
        },
      );
    } finally {
      if (!ownedBySheet) {
        disposeResources();
      }
    }
  }

  Future<void> _exportNativeSurfaces() async {
    final snapshot = _snapshot;
    if (snapshot == null) {
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    final status = await _nativeExportService.export(
      profile: widget.profile,
      presets: snapshot.presets,
    );
    if (!mounted) {
      return;
    }
    HapticService.success();
    setState(() => _exportStatus = status);
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          status.exportedSurfaceCount > 0
              ? 'Native payload exported for {count} surfaces.'.trWith({
                  'count': status.exportedSurfaceCount,
                })
              : 'Native payload export completed.'.tr(),
        ),
      ),
    );
  }

  GlobalKey _boundaryKeyFor(String id) {
    return _creatorBoundaryKeys.putIfAbsent(id, () => GlobalKey());
  }

  Future<void> _shareCreatorSurface(CreatorExportSurface creator) async {
    final key = _boundaryKeyFor(creator.id);
    setState(() => _sharingCreatorId = creator.id);
    try {
      final bytes = await _captureBoundaryBytes(key);
      final fileName =
          '${creator.title.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-')}-${creator.family.name}.png';
      await SharePlus.instance.share(
        ShareParams(
          files: <XFile>[
            XFile.fromData(bytes, mimeType: 'image/png', name: fileName),
          ],
          fileNameOverrides: <String>[fileName],
          subject: creator.title,
          text: creator.caption,
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Creator export failed: $error')));
    } finally {
      if (mounted) {
        setState(() => _sharingCreatorId = null);
      }
    }
  }

  Future<void> _exportAsPng(CreatorExportSurface creator) async {
    final key = _boundaryKeyFor(creator.id);
    setState(() => _sharingCreatorId = creator.id);
    try {
      final bytes = await _captureBoundaryBytes(key);
      final tempDir = await getTemporaryDirectory();
      final file = File(
        '${tempDir.path}/runcyra_share_${DateTime.now().millisecondsSinceEpoch}.png',
      );
      await file.writeAsBytes(bytes);
      HapticService.success();
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path)],
          text: 'My athletic stats from Runcyra \u{1F3C3}\u200D\u2642\uFE0F',
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        CyraSnackBar.build(
          message: 'Export failed: {error}'.trWith({'error': e}),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _sharingCreatorId = null);
      }
    }
  }

  Future<Uint8List> _captureBoundaryBytes(GlobalKey boundaryKey) async {
    await WidgetsBinding.instance.endOfFrame;
    final boundary =
        boundaryKey.currentContext?.findRenderObject()
            as RenderRepaintBoundary?;
    if (boundary == null) {
      throw Exception('Creator surface is not ready yet.');
    }
    final image = await boundary.toImage(pixelRatio: 3);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    if (data == null) {
      throw Exception('PNG rendering failed.');
    }
    return data.buffer.asUint8List();
  }

  Widget _field(TextEditingController controller, String label) {
    return TextField(
      controller: controller,
      style: const TextStyle(color: AppTheme.shellText),
      decoration: _decoration(label),
    );
  }

  InputDecoration _decoration(String label) {
    return InputDecoration(
      labelText: label,
      labelStyle: const TextStyle(color: AppTheme.shellMuted),
      filled: true,
      fillColor: AppTheme.shellBackground,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: AppTheme.inputBorderColor),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: AppTheme.inputBorderColor),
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
            title.tr(),
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              color: AppTheme.shellText,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          body.tr(),
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            color: AppTheme.shellMuted,
            height: 1.45,
          ),
        ),
      ],
    );
  }

  Color _accentFor(int score) => CommandScoreAccent.resolve(score);

  String _formatExportTime(DateTime? value) {
    if (value == null) {
      return 'Not exported yet'.tr();
    }
    final local = value.toLocal();
    final hour = local.hour.toString().padLeft(2, '0');
    final minute = local.minute.toString().padLeft(2, '0');
    return '${local.day}.${local.month}.${local.year} $hour:$minute';
  }
}

class CyberpunkGridPainter extends CustomPainter {
  final Color color;
  const CyberpunkGridPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color.withValues(alpha: 0.12)
      ..strokeWidth = 1.0;

    const spacing = 16.0;
    // Draw horizontal lines
    for (double y = 0; y < size.height; y += spacing) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
    // Draw vertical lines
    for (double x = 0; x < size.width; x += spacing) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
  }

  @override
  bool shouldRepaint(covariant CyberpunkGridPainter oldDelegate) =>
      color != oldDelegate.color;
}

class _ModalResourceOwner extends StatefulWidget {
  const _ModalResourceOwner({required this.onDispose, required this.child});

  final VoidCallback onDispose;
  final Widget child;

  @override
  State<_ModalResourceOwner> createState() => _ModalResourceOwnerState();
}

class _ModalResourceOwnerState extends State<_ModalResourceOwner> {
  @override
  void dispose() {
    widget.onDispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
