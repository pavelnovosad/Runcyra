import 'dart:io';
import '../cyra/accessible_draggable_sheet.dart';
import '../cyra/modal_semantics_scope.dart';
import 'dart:ui';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../cyra/cyra_focusable_tap.dart';
import 'package:flutter/rendering.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../models/training_session.dart';
import '../../models/user_profile.dart';
import '../../services/personal_best_level_system.dart';
import '../../services/accessibility_announcer.dart';
import '../../services/preferences/unit_preferences_service.dart';
import '../../localization/app_strings.dart';
import '../../theme/app_theme.dart';
import '../../theme/app_typography.dart';

({List<DisciplineProgressSnapshot> snapshots, HubSummary summary})
_buildPbSnapshotsIsolate(
  ({UserProfile profile, List<TrainingSession> sessions}) args,
) {
  final snapshots = PersonalBestLevelSystem.buildSnapshotsWithActivities(
    args.profile,
    args.sessions,
  );
  final summary = PersonalBestLevelSystem.buildHubSummary(snapshots);
  return (snapshots: snapshots, summary: summary);
}

class PersonalBestsProgressionHub extends StatefulWidget {
  final UserProfile profile;
  final List<TrainingSession> sessions;
  final VoidCallback onAddRecord;
  final ValueChanged<String> onImproveDiscipline;
  final void Function(String discipline, RecordEntry entry) onEditRecord;
  final void Function(String discipline, RecordEntry entry) onDeleteRecord;

  const PersonalBestsProgressionHub({
    super.key,
    required this.profile,
    required this.sessions,
    required this.onAddRecord,
    required this.onImproveDiscipline,
    required this.onEditRecord,
    required this.onDeleteRecord,
  });

  @override
  State<PersonalBestsProgressionHub> createState() =>
      _PersonalBestsProgressionHubState();
}

class _PersonalBestsProgressionHubState
    extends State<PersonalBestsProgressionHub> {
  static const String _allCategory = 'All disciplines';

  String _selectedCategory = _allCategory;
  bool _isSectionExpanded = false;
  bool _isExportingStory = false;
  final Set<String> _expandedDisciplines = <String>{};

  List<DisciplineProgressSnapshot> _snapshots =
      const <DisciplineProgressSnapshot>[];
  HubSummary _summary = PersonalBestLevelSystem.buildHubSummary(
    const <DisciplineProgressSnapshot>[],
  );
  bool _isComputingSnapshots = false;
  int _computeGeneration = 0;
  String? _lastComputeFingerprint;

  @override
  void initState() {
    super.initState();
    _recomputeSnapshots();
  }

  @override
  void didUpdateWidget(covariant PersonalBestsProgressionHub oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.profile, widget.profile) ||
        !identical(oldWidget.sessions, widget.sessions)) {
      _recomputeSnapshots();
    }
  }

  String _computeFingerprint(
    UserProfile profile,
    List<TrainingSession> sessions,
  ) {
    final buf = StringBuffer()
      ..write(profile.gender)
      ..write('|')
      ..write(profile.ageOn(DateTime.now()))
      ..write('|')
      ..write(profile.disciplineRecords.length);
    for (final rec in profile.disciplineRecords) {
      final cur = rec.current;
      buf
        ..write('|')
        ..write(rec.discipline)
        ..write(':')
        ..write(rec.entries.length)
        ..write(':')
        ..write(cur?.sessionId ?? '')
        ..write(':')
        ..write(cur?.performance ?? '')
        ..write(':')
        ..write(cur?.date.millisecondsSinceEpoch ?? 0);
    }
    buf
      ..write('||')
      ..write(sessions.length);
    if (sessions.isNotEmpty) {
      final first = sessions.first;
      final last = sessions.last;
      buf
        ..write('|')
        ..write(first.id)
        ..write(':')
        ..write(first.dateTime.millisecondsSinceEpoch)
        ..write('|')
        ..write(last.id)
        ..write(':')
        ..write(last.dateTime.millisecondsSinceEpoch);
    }
    return buf.toString();
  }

  void _recomputeSnapshots() {
    final profile = widget.profile;
    final sessions = widget.sessions;
    final fingerprint = _computeFingerprint(profile, sessions);
    if (_lastComputeFingerprint == fingerprint) return;
    _lastComputeFingerprint = fingerprint;

    final generation = ++_computeGeneration;
    if (sessions.isEmpty) {
      _snapshots = PersonalBestLevelSystem.buildSnapshotsWithActivities(
        profile,
        const <TrainingSession>[],
      );
      _summary = PersonalBestLevelSystem.buildHubSummary(_snapshots);
      _isComputingSnapshots = false;
      return;
    }

    _isComputingSnapshots = true;
    compute(_buildPbSnapshotsIsolate, (
      profile: profile,
      sessions: List<TrainingSession>.unmodifiable(sessions),
    )).then((result) {
      if (!mounted || generation != _computeGeneration) return;
      setState(() {
        _snapshots = result.snapshots;
        _summary = result.summary;
        _isComputingSnapshots = false;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final snapshots = _snapshots;
    final summary = _summary;

    if (snapshots.isEmpty) {
      if (_isComputingSnapshots) {
        return Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 20),
            child: Semantics(
              liveRegion: true,
              child: CircularProgressIndicator(semanticsLabel: 'Loading'.tr()),
            ),
          ),
        );
      }
      return _buildEmptyState(context);
    }

    final categories = <String>{
      _allCategory,
      ...snapshots.map((snapshot) => snapshot.benchmark.category),
    }.toList();
    final visible = _selectedCategory == _allCategory
        ? snapshots
        : snapshots
              .where(
                (snapshot) => snapshot.benchmark.category == _selectedCategory,
              )
              .toList();

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: Colors.black.withValues(alpha: 0.06),
          width: 0.8,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        children: [
          _buildSectionHeader(summary, snapshots.length),
          AnimatedSize(
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: _isSectionExpanded
                ? Padding(
                    padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildHeroCard(context, snapshots, summary),
                        const SizedBox(height: 18),
                        _buildCategoryFilters(
                          context,
                          categories,
                          snapshots,
                          visible.length,
                        ),
                        Semantics(
                          liveRegion: true,
                          container: true,
                          label: 'Filter {filter}: {count} shown'.trWith({
                            'filter': _selectedCategory,
                            'count':
                                '{n} benchmark|{n} benchmarks|{n} benchmarks'
                                    .trPlural(visible.length, context),
                          }, context),
                          child: const SizedBox(
                            width: double.infinity,
                            height: 0,
                          ),
                        ),
                        if (summary.missions.isNotEmpty) ...[
                          const SizedBox(height: 14),
                          _buildMissionRail(summary),
                        ],
                        const SizedBox(height: 16),
                        ...List<Widget>.generate(
                          visible.length,
                          (index) => Padding(
                            padding: EdgeInsets.only(
                              bottom: index == visible.length - 1 ? 12 : 16,
                            ),
                            child: _buildDisciplineCard(
                              context,
                              visible[index],
                              index,
                            ),
                          ),
                        ),
                        _buildAddCard(context),
                      ],
                    ),
                  )
                : Padding(
                    padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                    child: _buildCollapsedOverview(summary),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.black.withValues(alpha: 0.06)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Running milestones'.tr(context),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFF1C1C1E),
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.3,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              TextButton.icon(
                onPressed: widget.onAddRecord,
                icon: const Icon(Icons.add_rounded, size: 18),
                label: Text('Add'.tr(context)),
                style: TextButton.styleFrom(
                  foregroundColor: AppTheme.resolveLightForeground(
                    const Color(0xFFFF5E3A),
                    AppTheme.shellSurface,
                    minRatio: 4.5,
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  minimumSize: const Size(24, 24),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _buildMilestoneRow(
            UnitPreferencesService.instance.isImperial ? '3.1 mi' : '5 km',
            '--:--',
            'Target pace ~ {pace}'
                .tr(context)
                .replaceAll(
                  '{pace}',
                  UnitPreferencesService.instance.formatPaceSecondsPerKm(270),
                ),
          ),
          const Divider(height: 20, color: Color(0xFFE5E5EA)),
          _buildMilestoneRow(
            UnitPreferencesService.instance.isImperial ? '6.2 mi' : '10 km',
            '--:--',
            'Target pace ~ {pace}'
                .tr(context)
                .replaceAll(
                  '{pace}',
                  UnitPreferencesService.instance.formatPaceSecondsPerKm(285),
                ),
          ),
          const Divider(height: 20, color: Color(0xFFE5E5EA)),
          _buildMilestoneRow(
            'Half Marathon'.tr(context),
            '--:--',
            '{dist} endurance'
                .tr(context)
                .replaceAll(
                  '{dist}',
                  UnitPreferencesService.instance.formatDistance(
                    21.1,
                    decimals: 1,
                  ),
                ),
          ),
          const Divider(height: 20, color: Color(0xFFE5E5EA)),
          _buildMilestoneRow(
            'Marathon'.tr(context),
            '--:--',
            '{dist} classic distance'
                .tr(context)
                .replaceAll(
                  '{dist}',
                  UnitPreferencesService.instance.formatDistance(
                    42.2,
                    decimals: 1,
                  ),
                ),
          ),
        ],
      ),
    );
  }

  Widget _buildMilestoneRow(String title, String time, String subtitle) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: Color(0xFF111111),
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: const TextStyle(color: Color(0xFF6C6C70), fontSize: 12),
              ),
            ],
          ),
        ),
        Text(
          time,
          style: const TextStyle(
            color: Color(0xFF111111),
            fontSize: 16,
            fontWeight: FontWeight.w700,
            fontFeatures: [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }

  Widget _buildSectionHeader(HubSummary summary, int trackedCount) {
    final strongest = summary.strongest;
    final closestUpgrade = summary.closestUpgrade;

    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
      child: Row(
        children: [
          Expanded(
            child: CyraFocusableTap(
              useMaterialInk: true,
              expand: true,
              expanded: _isSectionExpanded,
              borderRadius: BorderRadius.circular(24),
              onTap: () {
                setState(() {
                  _isSectionExpanded = !_isSectionExpanded;
                });
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    const Icon(
                      Icons.emoji_events_outlined,
                      color: Color(0xFF111111),
                      size: 24,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Semantics(
                            header: true,
                            headingLevel: 2,
                            child: Text(
                              'Personal Bests'.tr(context),
                              style: const TextStyle(
                                color: Color(0xFF111111),
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            strongest == null
                                ? 'Track your records by discipline and push your limits.'
                                      .tr(context)
                                : '{count} tracked · best {best} · next goal {next}'
                                      .tr(context)
                                      .replaceAll('{count}', '$trackedCount')
                                      .replaceAll(
                                        '{best}',
                                        strongest.record.discipline,
                                      )
                                      .replaceAll(
                                        '{next}',
                                        closestUpgrade?.record.discipline ??
                                            '--',
                                      ),
                            style: const TextStyle(
                              color: Color(0xFF6C6C70),
                              fontSize: 12.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    AnimatedRotation(
                      duration: const Duration(milliseconds: 220),
                      turns: _isSectionExpanded ? 0.0 : 0.5,
                      child: const Icon(
                        Icons.keyboard_arrow_up_rounded,
                        color: Color(0xFF6C6C70),
                        size: 28,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          _buildShareButton(summary),
        ],
      ),
    );
  }

  Widget _buildCollapsedOverview(HubSummary summary) {
    final strongest = summary.strongest;
    final closestUpgrade = summary.closestUpgrade;
    final neglected = summary.neglected;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppTheme.shellBackground,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.black.withValues(alpha: 0.05)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              _Pill(
                label: 'Average {score} pts'
                    .tr(context)
                    .replaceAll('{score}', '${summary.averageScore}'),
                backgroundColor: Colors.white,
                foregroundColor: const Color(0xFF1C1C1E),
              ),
              if (closestUpgrade != null)
                _Pill(
                  label: 'Next: {discipline}'
                      .tr(context)
                      .replaceAll(
                        '{discipline}',
                        closestUpgrade.record.discipline,
                      ),
                  backgroundColor: const Color(
                    0xFFFF5E3A,
                  ).withValues(alpha: 0.14),
                  foregroundColor: AppTheme.resolveLightForeground(
                    const Color(0xFFFF5E3A),
                    AppTheme.shellBackground,
                    tintAlpha: 0.14,
                    minRatio: 4.5,
                  ),
                ),
              if (strongest != null)
                _Pill(
                  label: 'Best: {discipline}'
                      .tr(context)
                      .replaceAll('{discipline}', strongest.record.discipline),
                  backgroundColor: const Color(
                    0xFF34C759,
                  ).withValues(alpha: 0.14),
                  foregroundColor: AppTheme.resolveLightForeground(
                    const Color(0xFF34C759),
                    AppTheme.shellBackground,
                    tintAlpha: 0.14,
                    minRatio: 4.5,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),
          _CollapsedLine(
            label: 'Closest upgrade'.tr(context),
            body: closestUpgrade == null
                ? 'All visible disciplines are already at the top tier.'.tr(
                    context,
                  )
                : '{discipline} is closest to upgrading with target {target}.'
                      .tr(context)
                      .replaceAll(
                        '{discipline}',
                        closestUpgrade.record.discipline,
                      )
                      .replaceAll(
                        '{target}',
                        closestUpgrade.formattedNextTarget ?? '--',
                      ),
          ),
          const SizedBox(height: 8),
          _CollapsedLine(
            label: 'Do not forget'.tr(context),
            body: neglected == null
                ? 'Log times for accurate improvement predictions.'.tr(context)
                : '{discipline} has been waiting longest for a new record.'
                      .tr(context)
                      .replaceAll('{discipline}', neglected.record.discipline),
          ),
        ],
      ),
    );
  }

  Widget _buildShareButton(HubSummary summary) {
    return FilledButton.icon(
      onPressed: _isExportingStory ? null : () => _openStoryStudio(summary),
      icon: _isExportingStory
          ? SizedBox(
              width: 16,
              height: 16,
              child: Semantics(
                liveRegion: true,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  semanticsLabel: 'Loading'.tr(),
                ),
              ),
            )
          : const Icon(Icons.ios_share_rounded, size: 18),
      label: Text('Share'.tr()),
      style: FilledButton.styleFrom(
        backgroundColor: const Color(0xFF007AFF),
        foregroundColor: AppTheme.onSurfaceForBackground(
          const Color(0xFF007AFF),
        ),
        iconColor: AppTheme.onSurfaceForBackground(const Color(0xFF007AFF)),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        textStyle: const TextStyle(fontWeight: FontWeight.w700),
      ),
    );
  }

  void _openStoryStudio(HubSummary summary) {
    final strongest = summary.strongest;
    final closestUpgrade = summary.closestUpgrade;
    if (strongest == null) return;
    final boundaryKey = GlobalKey();

    showCyraModalBottomSheet<void>(
      context: context,
      semanticLabel: 'Story Export'.tr(context),
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return SafeArea(
          child: AccessibleDraggableSheet(
            initialChildSize: 0.88,
            maxChildSize: 0.94,
            minChildSize: 0.65,
            expand: false,
            builder: (context, controller) {
              return Container(
                decoration: const BoxDecoration(
                  color: Color(0xFFF2F2F7),
                  borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
                ),
                child: ListView(
                  controller: controller,
                  padding: const EdgeInsets.fromLTRB(18, 18, 18, 28),
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Semantics(
                      header: true,
                      headingLevel: 2,
                      child: Text(
                        'Story Export'.tr(),
                        style: const TextStyle(
                          color: Color(0xFF1C1C1E),
                          fontSize: 22,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Create a share card for Instagram Story or save it as a PNG.'
                          .tr(context),
                      style: const TextStyle(
                        color: Color(0xFF6C6C70),
                        fontSize: 13.5,
                        height: 1.45,
                      ),
                    ),
                    const SizedBox(height: 18),
                    Center(
                      child: RepaintBoundary(
                        key: boundaryKey,
                        child: _StoryShareCard(
                          profile: widget.profile,
                          summary: summary,
                          strongest: strongest,
                          closestUpgrade: closestUpgrade,
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _isExportingStory
                                ? null
                                : () => _saveStoryPng(
                                    boundaryKey: boundaryKey,
                                    summary: summary,
                                  ),
                            icon: const Icon(Icons.download_rounded),
                            label: Text('Save PNG'.tr(context)),
                            style:
                                OutlinedButton.styleFrom(
                                  foregroundColor: const Color(0xFF1C1C1E),
                                  backgroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 14,
                                  ),
                                ).copyWith(
                                  side: AppTheme.focusableBorderSide(
                                    AppTheme.outlinedButtonBorderColor,
                                  ),
                                ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: _isExportingStory
                                ? null
                                : () => _shareStoryImage(
                                    boundaryKey: boundaryKey,
                                    summary: summary,
                                  ),
                            icon: const Icon(Icons.send_rounded),
                            label: Text('Share'.tr(context)),
                            style: FilledButton.styleFrom(
                              backgroundColor: const Color(0xFF007AFF),
                              foregroundColor: AppTheme.onSurfaceForBackground(
                                const Color(0xFF007AFF),
                              ),
                              iconColor: AppTheme.onSurfaceForBackground(
                                const Color(0xFF007AFF),
                              ),
                              padding: const EdgeInsets.symmetric(vertical: 14),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Tip: after tapping Share you can choose Instagram on your phone to post it as a Story image.'
                          .tr(context),
                      style: const TextStyle(
                        color: Color(0xFF6C6C70),
                        fontSize: 12,
                        height: 1.45,
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        );
      },
    );
  }

  Future<void> _saveStoryPng({
    required GlobalKey boundaryKey,
    required HubSummary summary,
  }) async {
    final bytes = await _captureStoryBytes(boundaryKey);
    if (bytes == null || !mounted) return;

    final strongestSlug =
        summary.strongest?.record.discipline.toLowerCase().replaceAll(
          RegExp(r'[^a-z0-9]+'),
          '-',
        ) ??
        'personal-bests';
    final path = await FilePicker.platform.saveFile(
      dialogTitle: 'Save story image',
      fileName: 'pb-story-$strongestSlug.png',
      type: FileType.custom,
      allowedExtensions: const ['png'],
      bytes: bytes,
    );

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          path == null
              ? 'Story save was cancelled.'.tr()
              : 'Story image saved to {path}'.tr().replaceAll('{path}', path),
        ),
      ),
    );
  }

  Future<void> _shareStoryImage({
    required GlobalKey boundaryKey,
    required HubSummary summary,
  }) async {
    final bytes = await _captureStoryBytes(boundaryKey);
    if (bytes == null || !mounted) return;

    final tempDir = await getTemporaryDirectory();
    final strongestSlug =
        summary.strongest?.record.discipline.toLowerCase().replaceAll(
          RegExp(r'[^a-z0-9]+'),
          '-',
        ) ??
        'personal-bests';
    final file = File('${tempDir.path}/pb-story-$strongestSlug.png');
    await file.writeAsBytes(bytes, flush: true);

    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path, mimeType: 'image/png')],
        text: 'My athletics progression card',
        subject: 'Personal best story',
      ),
    );
  }

  Future<Uint8List?> _captureStoryBytes(GlobalKey boundaryKey) async {
    if (_isExportingStory) return null;
    setState(() {
      _isExportingStory = true;
    });

    try {
      await WidgetsBinding.instance.endOfFrame;
      final boundary =
          boundaryKey.currentContext?.findRenderObject()
              as RenderRepaintBoundary?;
      if (boundary == null) {
        throw Exception('Story preview is not ready yet.');
      }

      final image = await boundary.toImage(pixelRatio: 3);
      final data = await image.toByteData(format: ImageByteFormat.png);
      if (data == null) {
        throw Exception('Could not render story image.');
      }
      return data.buffer.asUint8List();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Story export failed: {error}'.trWith(<String, Object?>{
                'error': error,
              }),
            ),
          ),
        );
      }
      return null;
    } finally {
      if (mounted) {
        setState(() {
          _isExportingStory = false;
        });
      }
    }
  }

  Widget _buildHeroCard(
    BuildContext context,
    List<DisciplineProgressSnapshot> snapshots,
    HubSummary summary,
  ) {
    final closestUpgrade = summary.closestUpgrade;
    final breakthroughs = PersonalBestLevelSystem.totalBreakthroughs(snapshots);
    final strongest = summary.strongest;
    final neglected = summary.neglected;
    final heroBand =
        PersonalBestLevelSystem.levels[summary.averageLevel.round().clamp(
          0,
          PersonalBestLevelSystem.levels.length - 1,
        )];

    return Container(
      padding: const EdgeInsets.all(1.2),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(30),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            heroBand.color.withValues(alpha: 0.95),
            const Color(0xFF1D4ED8),
            const Color(0xFFF97316),
          ],
        ),
        boxShadow: [
          BoxShadow(
            color: heroBand.color.withValues(alpha: 0.18),
            blurRadius: 26,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(29),
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(29),
          ),
          child: Stack(
            children: [
              Positioned(
                top: -40,
                right: -20,
                child: _buildOrb(
                  size: 150,
                  colors: [
                    heroBand.color.withValues(alpha: 0.12),
                    Colors.transparent,
                  ],
                ),
              ),
              Positioned(
                bottom: -60,
                left: -10,
                child: _buildOrb(
                  size: 180,
                  colors: [
                    const Color(0xFF007AFF).withValues(alpha: 0.08),
                    Colors.transparent,
                  ],
                ),
              ),
              Positioned.fill(
                child: ExcludeSemantics(
                  child: CustomPaint(painter: _GridPainter()),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 22, 22, 20),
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
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: heroBand.color.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(
                                    color: heroBand.color.withValues(
                                      alpha: 0.24,
                                    ),
                                  ),
                                ),
                                child: Text(
                                  'Performance Ladder'.tr(),
                                  style: TextStyle(
                                    color: heroBand.color,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 1.1,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 14),
                              Text(
                                heroBand.name,
                                style: const TextStyle(
                                  color: Color(0xFF1C1C1E),
                                  fontSize: 34,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: -1.2,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'A premium progression system for PBs, calibrated by event type and current performance banding.'
                                    .tr(),
                                style: const TextStyle(
                                  color: Color(0xFF6C6C70),
                                  height: 1.5,
                                  fontSize: 14,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 14,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF2F2F7),
                            borderRadius: BorderRadius.circular(22),
                            border: Border.all(
                              color: Colors.black.withValues(alpha: 0.06),
                            ),
                          ),
                          child: Column(
                            children: [
                              Text(
                                widget.profile.level.toString(),
                                style: const TextStyle(
                                  color: Color(0xFF1C1C1E),
                                  fontSize: 28,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                              Text(
                                'profile level'.tr(),
                                style: const TextStyle(
                                  color: Color(0xFF6C6C70),
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 22),
                    Row(
                      children: [
                        Expanded(
                          child: _HeroMetricTile(
                            label: 'Average score',
                            value: summary.averageScore.toString(),
                            caption: 'WA-inspired points',
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _HeroMetricTile(
                            label: 'Breakthroughs',
                            value: breakthroughs.toString(),
                            caption: 'record steps logged',
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: _HeroMetricTile(
                            label: 'Strongest event',
                            value: strongest?.record.discipline ?? '--',
                            caption:
                                strongest?.currentBand.name ?? 'No PBs yet',
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _HeroMetricTile(
                            label: 'Disciplines tracked',
                            value: snapshots.length.toString(),
                            caption: widget.profile.birthYear == null
                                ? widget.profile.gender.label
                                : '${widget.profile.gender.label} • ${DateTime.now().year - widget.profile.birthYear!}y',
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF2F2F7),
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(
                          color: Colors.black.withValues(alpha: 0.06),
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(14),
                              color: heroBand.color.withValues(alpha: 0.14),
                            ),
                            child: Icon(
                              Icons.trending_up_rounded,
                              color: heroBand.color,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  closestUpgrade == null
                                      ? 'Every visible discipline is maxed for the current ladder.'
                                      : '${closestUpgrade.record.discipline} is the nearest upgrade.',
                                  style: const TextStyle(
                                    color: Color(0xFF1C1C1E),
                                    fontWeight: FontWeight.w700,
                                    fontSize: 14,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  closestUpgrade == null
                                      ? 'Log a stronger mark to keep extending the ladder.'
                                      : 'Needs ${closestUpgrade.formattedNextTarget ?? '--'} to unlock ${closestUpgrade.nextBand?.name ?? 'the next tier'}${closestUpgrade.improvementLabel != null ? ' (${closestUpgrade.improvementLabel})' : ''}.',
                                  style: const TextStyle(
                                    color: Color(0xFF6C6C70),
                                    fontSize: 12.5,
                                    height: 1.4,
                                  ),
                                ),
                                if (neglected != null) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    'Most neglected right now: {discipline}.'
                                        .trWith({
                                          'discipline':
                                              neglected.record.discipline,
                                        }),
                                    style: const TextStyle(
                                      color: AppTheme.shellMuted,
                                      fontSize: 11.5,
                                    ),
                                  ),
                                ],
                              ],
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
    );
  }

  Widget _buildCategoryFilters(
    BuildContext context,
    List<String> categories,
    List<DisciplineProgressSnapshot> snapshots,
    int currentVisibleCount,
  ) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 42),
      child: Semantics(
        role: SemanticsRole.radioGroup,
        container: true,
        explicitChildNodes: true,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (var index = 0; index < categories.length; index++) ...[
                if (index > 0) const SizedBox(width: 8),
                Builder(
                  builder: (context) {
                    final category = categories[index];
                    final selected = category == _selectedCategory;
                    return CyraFocusableTap(
                      selected: selected,
                      checked: selected,
                      inMutuallyExclusiveGroup: true,
                      useMaterialInk: true,
                      enforceMinTargetSize: false,
                      onTap: () {
                        if (_selectedCategory == category) return;
                        final nextCount = category == _allCategory
                            ? snapshots.length
                            : snapshots
                                  .where(
                                    (s) => s.benchmark.category == category,
                                  )
                                  .length;
                        setState(() {
                          _selectedCategory = category;
                        });
                        if (nextCount == currentVisibleCount) {
                          AccessibilityAnnouncer.announce(
                            context,
                            'Filter {filter}: {count} shown'.trWith({
                              'filter': category,
                              'count':
                                  '{n} benchmark|{n} benchmarks|{n} benchmarks'
                                      .trPlural(nextCount, context),
                            }, context),
                          );
                        }
                      },
                      borderRadius: BorderRadius.circular(999),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 240),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(999),
                          color: selected
                              ? const Color(0xFF007AFF)
                              : Colors.white,
                          border: Border.all(
                            color: selected
                                ? const Color(0xFF007AFF)
                                : Colors.black.withValues(alpha: 0.08),
                          ),
                        ),
                        child: Text(
                          category,
                          style: TextStyle(
                            color: selected
                                ? Colors.white
                                : const Color(0xFF1C1C1E),
                            fontWeight: FontWeight.w700,
                            fontSize: 12.5,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMissionRail(HubSummary summary) {
    Widget buildCard(dynamic mission, {required bool stacked}) {
      return Container(
        width: stacked ? double.infinity : 250,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: Colors.black.withValues(alpha: 0.06)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.03),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              mission.title,
              style: const TextStyle(
                color: Color(0xFF1C1C1E),
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              mission.subtitle,
              style: const TextStyle(
                color: Color(0xFF6C6C70),
                fontSize: 12.5,
                height: 1.4,
              ),
            ),
            if (stacked) const SizedBox(height: 10) else const Spacer(),
            Text(
              mission.discipline,
              style: const TextStyle(
                color: AppTheme.accessibleBlue,
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 360 ||
            MediaQuery.textScalerOf(context).scale(1) > 1.3) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < summary.missions.length; i++) ...[
                if (i > 0) const SizedBox(height: 10),
                buildCard(summary.missions[i], stacked: true),
              ],
            ],
          );
        }
        return SizedBox(
          height: 118,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: summary.missions.length,
            separatorBuilder: (context, index) => const SizedBox(width: 10),
            itemBuilder: (context, index) =>
                buildCard(summary.missions[index], stacked: false),
          ),
        );
      },
    );
  }

  Widget _buildDisciplineCard(
    BuildContext context,
    DisciplineProgressSnapshot snapshot,
    int index,
  ) {
    final expanded = _expandedDisciplines.contains(snapshot.record.discipline);
    final nextBand = snapshot.nextBand;
    final accent = snapshot.currentBand.color;
    const surface = Colors.white;

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 420 + index * 70),
      curve: Curves.easeOutCubic,
      builder: (context, value, child) {
        return Transform.translate(
          offset: Offset(0, 20 * (1 - value)),
          child: Opacity(opacity: value, child: child),
        );
      },
      child: Container(
        padding: const EdgeInsets.all(1.1),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(28),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              accent.withValues(alpha: 0.45),
              const Color(0xFFE2E8F0),
              Colors.black.withValues(alpha: 0.08),
            ],
          ),
          boxShadow: [
            BoxShadow(
              color: accent.withValues(alpha: 0.16),
              blurRadius: 24,
              offset: const Offset(0, 12),
            ),
          ],
        ),
        child: Container(
          decoration: BoxDecoration(
            color: surface,
            borderRadius: BorderRadius.circular(27),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(27),
            child: Stack(
              children: [
                Positioned(
                  right: -10,
                  top: -20,
                  child: _buildOrb(
                    size: 120,
                    colors: [
                      accent.withValues(alpha: 0.13),
                      Colors.transparent,
                    ],
                  ),
                ),
                Positioned.fill(
                  child: ExcludeSemantics(
                    child: CustomPaint(painter: _CardStripePainter(accent)),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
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
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: [
                                    _Pill(
                                      label: snapshot.benchmark.sport,
                                      backgroundColor: const Color(0xFFF1F5F9),
                                      foregroundColor: const Color(0xFF334155),
                                    ),
                                    _Pill(
                                      label: snapshot.benchmark.category,
                                      backgroundColor: accent.withValues(
                                        alpha: 0.10,
                                      ),
                                      foregroundColor: accent,
                                    ),
                                    _Pill(
                                      label: snapshot.currentBand.name,
                                      backgroundColor: const Color(0xFF161618),
                                      foregroundColor: Colors.white,
                                    ),
                                    _Pill(
                                      label: snapshot.benchmark.benchmarkLabel,
                                      backgroundColor: const Color(0xFFF8FAFC),
                                      foregroundColor: const Color(0xFF475569),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  snapshot.record.discipline,
                                  style: const TextStyle(
                                    color: Color(0xFF161618),
                                    fontWeight: FontWeight.w900,
                                    fontSize: 26,
                                    letterSpacing: -0.8,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  snapshot.benchmark.summary,
                                  style: const TextStyle(
                                    color: Color(0xFF475569),
                                    fontSize: 13.2,
                                    height: 1.45,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 10),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              FilledButton.icon(
                                onPressed: () => widget.onImproveDiscipline(
                                  snapshot.record.discipline,
                                ),
                                icon: const Icon(Icons.bolt_rounded, size: 18),
                                label: Text('Improve'.tr()),
                                style: FilledButton.styleFrom(
                                  backgroundColor: const Color(0xFF161618),
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 11,
                                  ),
                                  textStyle: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              Semantics(
                                expanded: expanded,
                                child: IconButton(
                                  tooltip: expanded
                                      ? 'Collapse'.tr()
                                      : 'Expand'.tr(),
                                  onPressed: () {
                                    setState(() {
                                      if (expanded) {
                                        _expandedDisciplines.remove(
                                          snapshot.record.discipline,
                                        );
                                      } else {
                                        _expandedDisciplines.add(
                                          snapshot.record.discipline,
                                        );
                                      }
                                    });
                                  },
                                  icon: Icon(
                                    expanded
                                        ? Icons.keyboard_arrow_up_rounded
                                        : Icons.keyboard_arrow_down_rounded,
                                    color: const Color(0xFF334155),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  snapshot.formattedCurrentMark,
                                  style: TextStyle(
                                    color: accent,
                                    fontSize: 34,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: -1.2,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  nextBand == null
                                      ? 'You are already sitting in the top visible band.'
                                      : 'Next unlock: ${nextBand.name} at ${snapshot.formattedNextTarget ?? '--'}',
                                  style: const TextStyle(
                                    color: Color(0xFF475569),
                                    fontSize: 13,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: [
                                    _Pill(
                                      label: snapshot.scoreLabel,
                                      backgroundColor: const Color(0xFFEEF2FF),
                                      foregroundColor: const Color(0xFF4338CA),
                                    ),
                                    _Pill(
                                      label: snapshot.percentileLabel,
                                      backgroundColor: const Color(0xFFFFF7ED),
                                      foregroundColor: const Color(0xFFEA580C),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          Container(
                            width: 76,
                            height: 76,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: accent.withValues(alpha: 0.11),
                            ),
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                SizedBox(
                                  width: 76,
                                  height: 76,
                                  child: CircularProgressIndicator(
                                    value: snapshot.normalizedProgress.clamp(
                                      0.05,
                                      1.0,
                                    ),
                                    semanticsLabel: 'Progress'.tr(),
                                    strokeWidth: 6,
                                    backgroundColor:
                                        AppTheme.progressTrackColor,
                                    valueColor: AlwaysStoppedAnimation<Color>(
                                      accent,
                                    ),
                                  ),
                                ),
                                Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Text(
                                      '${snapshot.currentLevelIndex + 1}/8',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w900,
                                        color: Color(0xFF161618),
                                      ),
                                    ),
                                    Text(
                                      'tier'.tr(),
                                      style: TextStyle(
                                        fontSize: 10,
                                        color: Color(0xFF64748B),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      _buildLevelTrack(snapshot, accent),
                      const SizedBox(height: 16),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: snapshot.benchmark.focusTags
                            .map(
                              (tag) => _Pill(
                                label: tag,
                                backgroundColor: const Color(0xFFF8FAFC),
                                foregroundColor: const Color(0xFF334155),
                              ),
                            )
                            .toList(),
                      ),
                      AnimatedSize(
                        duration: const Duration(milliseconds: 260),
                        curve: Curves.easeOutCubic,
                        child: expanded
                            ? Padding(
                                padding: const EdgeInsets.only(top: 18),
                                child: Column(
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          child: _InsightTile(
                                            label: 'Upgrade gap',
                                            value:
                                                snapshot.improvementLabel ??
                                                'Locked',
                                            caption: nextBand == null
                                                ? 'Top visible tier'
                                                : nextBand.name,
                                            accent: accent,
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: _InsightTile(
                                            label: 'Population edge',
                                            value: snapshot.percentileLabel,
                                            caption:
                                                'estimated percentile standing',
                                            accent: accent,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 12),
                                    Row(
                                      children: [
                                        Expanded(
                                          child: _InsightTile(
                                            label: 'Prediction',
                                            value:
                                                snapshot.predictionLabel ??
                                                'Need more history',
                                            caption: snapshot.nextBand == null
                                                ? 'top visible tier'
                                                : 'estimated next unlock',
                                            accent: accent,
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: _InsightTile(
                                            label: 'Mission',
                                            value: snapshot.mission.title,
                                            caption: snapshot.mission.subtitle,
                                            accent: accent,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 14),
                                    _TrendCard(
                                      snapshot: snapshot,
                                      accent: accent,
                                    ),
                                    const SizedBox(height: 14),
                                    _TrainingCard(
                                      prescription:
                                          snapshot.trainingPrescription,
                                      accent: accent,
                                    ),
                                    const SizedBox(height: 14),
                                    _RecordTile(
                                      title: 'Current personal best',
                                      entry: snapshot.currentEntry,
                                      badge: 'Now',
                                      badgeColor: accent,
                                      onMenu:
                                          snapshot.currentEntry?.isManual ==
                                              true
                                          ? (value) {
                                              final entry =
                                                  snapshot.currentEntry;
                                              if (entry == null) return;
                                              if (value == 'edit') {
                                                widget.onEditRecord(
                                                  snapshot.record.discipline,
                                                  entry,
                                                );
                                              } else {
                                                widget.onDeleteRecord(
                                                  snapshot.record.discipline,
                                                  entry,
                                                );
                                              }
                                            }
                                          : null,
                                    ),
                                    if (snapshot.previousEntry != null) ...[
                                      const SizedBox(height: 10),
                                      _RecordTile(
                                        title: 'Previous benchmark',
                                        entry: snapshot.previousEntry,
                                        badge: 'Prev',
                                        badgeColor: const Color(0xFF94A3B8),
                                        onMenu:
                                            snapshot.previousEntry?.isManual ==
                                                true
                                            ? (value) {
                                                final entry =
                                                    snapshot.previousEntry;
                                                if (entry == null) return;
                                                if (value == 'edit') {
                                                  widget.onEditRecord(
                                                    snapshot.record.discipline,
                                                    entry,
                                                  );
                                                } else {
                                                  widget.onDeleteRecord(
                                                    snapshot.record.discipline,
                                                    entry,
                                                  );
                                                }
                                              }
                                            : null,
                                      ),
                                    ],
                                  ],
                                ),
                              )
                            : const SizedBox.shrink(),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLevelTrack(DisciplineProgressSnapshot snapshot, Color accent) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              'Current tier progress'.tr(),
              style: const TextStyle(
                color: AppTheme.shellMuted,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
            const Spacer(),
            if (snapshot.nextBand != null)
              Text(
                snapshot.improvementLabel ?? '',
                style: TextStyle(
                  color: accent,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: LinearProgressIndicator(
            minHeight: 12,
            value: snapshot.progressWithinLevel.clamp(0.02, 1.0),
            backgroundColor: AppTheme.progressTrackColor,
            valueColor: AlwaysStoppedAnimation<Color>(accent),
            semanticsLabel: 'Current tier progress'.tr(),
          ),
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: List<Widget>.generate(
            PersonalBestLevelSystem.levels.length,
            (index) {
              final band = PersonalBestLevelSystem.levels[index];
              final isCurrent = index == snapshot.currentLevelIndex;
              final isUnlocked = index <= snapshot.currentLevelIndex;
              final isNext = index == snapshot.nextLevelIndex;

              return AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  color: isCurrent
                      ? band.color.withValues(alpha: 0.18)
                      : isUnlocked
                      ? const Color(0xFFF8FAFC)
                      : const Color(0xFFF1F5F9),
                  border: Border.all(
                    color: isCurrent
                        ? band.color
                        : isNext
                        ? accent.withValues(alpha: 0.35)
                        : Colors.transparent,
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      band.shortName,
                      style: TextStyle(
                        color: isCurrent
                            ? band.color
                            : isUnlocked
                            ? const Color(0xFF334155)
                            : const Color(0xFF94A3B8),
                        fontWeight: FontWeight.w800,
                        fontSize: 11,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      band.name,
                      style: TextStyle(
                        color: isCurrent
                            ? const Color(0xFF161618)
                            : const Color(0xFF475569),
                        fontSize: 10.5,
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildAddCard(BuildContext context) {
    return CyraFocusableTap(
      useMaterialInk: true,
      expand: true,
      onTap: widget.onAddRecord,
      borderRadius: BorderRadius.circular(24),
      child: Ink(
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: const Color(0xFF161618),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(Icons.add_rounded, color: Colors.white),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Add another discipline'.tr(),
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Create a new ladder and start tracking what unlocks each next tier.'
                          .tr(),
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.62),
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.arrow_forward_rounded,
                color: Colors.white.withValues(alpha: 0.58),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildOrb({required double size, required List<Color> colors}) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(colors: colors),
        ),
      ),
    );
  }
}

class _HeroMetricTile extends StatelessWidget {
  final String label;
  final String value;
  final String caption;

  const _HeroMetricTile({
    required this.label,
    required this.value,
    required this.caption,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE5E5EA), width: 0.8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(color: Color(0xFF6C6C70), fontSize: 12),
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: const TextStyle(
              color: Color(0xFF111111),
              fontSize: 24,
              fontWeight: FontWeight.w800,
            ),
          ),
          Text(
            caption,
            style: const TextStyle(color: AppTheme.shellMuted, fontSize: 11),
          ),
        ],
      ),
    );
  }
}

class _InsightTile extends StatelessWidget {
  final String label;
  final String value;
  final String caption;
  final Color accent;

  const _InsightTile({
    required this.label,
    required this.value,
    required this.caption,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(color: Color(0xFF64748B), fontSize: 12),
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: TextStyle(
              color: accent,
              fontSize: 18,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            caption,
            style: const TextStyle(color: AppTheme.shellMuted, fontSize: 11.5),
          ),
        ],
      ),
    );
  }
}

class _TrendCard extends StatelessWidget {
  final DisciplineProgressSnapshot snapshot;
  final Color accent;

  const _TrendCard({required this.snapshot, required this.accent});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Progression timeline'.tr(),
            style: TextStyle(
              color: Color(0xFF161618),
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 92,
            child: Semantics(
              image: true,
              label: snapshot.progression.isEmpty
                  ? 'Progression timeline chart'
                  : 'Progression timeline chart, ${snapshot.progression.length} entries, '
                        'latest ${snapshot.progression.last.entry.performance}',
              child: CustomPaint(
                painter: _TrendPainter(snapshot.progression, accent),
                child: Container(),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: snapshot.progression.reversed.take(4).map((point) {
              return _Pill(
                label:
                    '${DateFormat('d.M.yy').format(point.entry.date)} · ${point.entry.performance}',
                backgroundColor: Colors.white,
                foregroundColor: const Color(0xFF475569),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}

class _TrainingCard extends StatelessWidget {
  final TrainingPrescription prescription;
  final Color accent;

  const _TrainingCard({required this.prescription, required this.accent});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.fitness_center_rounded,
                  color: accent,
                  size: 18,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  prescription.title,
                  style: const TextStyle(
                    color: Color(0xFF161618),
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            prescription.objective,
            style: const TextStyle(
              color: Color(0xFF475569),
              fontSize: 12.5,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 10),
          _TrainingLine(label: 'Primary', body: prescription.primarySession),
          const SizedBox(height: 6),
          _TrainingLine(label: 'Support', body: prescription.supportSession),
          const SizedBox(height: 6),
          _TrainingLine(label: 'Recovery', body: prescription.recoveryCue),
        ],
      ),
    );
  }
}

class _TrainingLine extends StatelessWidget {
  final String label;
  final String body;

  const _TrainingLine({required this.label, required this.body});

  @override
  Widget build(BuildContext context) {
    return Text.rich(
      TextSpan(
        style: const TextStyle(
          color: Color(0xFF475569),
          fontSize: 12.5,
          height: 1.4,
        ),
        children: [
          TextSpan(
            text: '$label: ',
            style: const TextStyle(
              color: Color(0xFF161618),
              fontWeight: FontWeight.w700,
            ),
          ),
          TextSpan(text: body),
        ],
      ),
    );
  }
}

class _CollapsedLine extends StatelessWidget {
  final String label;
  final String body;

  const _CollapsedLine({required this.label, required this.body});

  @override
  Widget build(BuildContext context) {
    return Text.rich(
      TextSpan(
        style: const TextStyle(
          color: Color(0xFF475569),
          fontSize: 12.5,
          height: 1.45,
        ),
        children: [
          TextSpan(
            text: '$label: ',
            style: const TextStyle(
              color: Color(0xFF161618),
              fontWeight: FontWeight.w800,
            ),
          ),
          TextSpan(text: body),
        ],
      ),
    );
  }
}

class _RecordTile extends StatelessWidget {
  final String title;
  final RecordEntry? entry;
  final String badge;
  final Color badgeColor;
  final ValueChanged<String>? onMenu;

  const _RecordTile({
    required this.title,
    required this.entry,
    required this.badge,
    required this.badgeColor,
    required this.onMenu,
  });

  @override
  Widget build(BuildContext context) {
    if (entry == null) {
      return const SizedBox.shrink();
    }

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: badgeColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                badge,
                style: TextStyle(
                  color: badgeColor,
                  fontWeight: FontWeight.w800,
                  fontSize: 11,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      color: Color(0xFF64748B),
                      fontSize: 11.5,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    entry!.performance,
                    style: const TextStyle(
                      color: Color(0xFF161618),
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${DateFormat('d MMM yyyy').format(entry!.date)}${entry!.location != null ? ' • ${entry!.location}' : ''}',
                    style: const TextStyle(
                      color: AppTheme.shellMuted,
                      fontSize: 11.5,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    entry!.isActivityDerived
                        ? 'Auto from uploaded activity'
                        : 'Manual record',
                    style: TextStyle(
                      color: entry!.isActivityDerived
                          ? const Color(0xFF1D4ED8)
                          : const Color(0xFF64748B),
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            if (onMenu != null)
              PopupMenuButton<String>(
                tooltip: 'Record options'.tr(context),
                onSelected: onMenu,
                itemBuilder: (context) => [
                  PopupMenuItem(
                    value: 'edit',
                    child: Row(
                      children: [
                        Icon(Icons.edit_outlined, size: 18),
                        SizedBox(width: 8),
                        Text('Edit'.tr()),
                      ],
                    ),
                  ),
                  PopupMenuItem(
                    value: 'delete',
                    child: Row(
                      children: [
                        Icon(
                          Icons.delete_outline,
                          size: 18,
                          color: AppTheme.resolveLightStatusTone(
                            Colors.red,
                            surface: AppTheme.shellSurface,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Delete'.tr(),
                          style: TextStyle(
                            color: AppTheme.resolveLightStatusTone(
                              Colors.red,
                              surface: AppTheme.shellSurface,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                icon: const Icon(
                  Icons.more_horiz_rounded,
                  color: Color(0xFF64748B),
                ),
              )
            else
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 6),
                child: Icon(
                  Icons.auto_awesome_rounded,
                  color: Color(0xFF94A3B8),
                  size: 18,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  final String label;
  final Color backgroundColor;
  final Color foregroundColor;

  const _Pill({
    required this.label,
    required this.backgroundColor,
    required this.foregroundColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: foregroundColor,
          fontSize: 11,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _StoryShareCard extends StatelessWidget {
  final UserProfile profile;
  final HubSummary summary;
  final DisciplineProgressSnapshot strongest;
  final DisciplineProgressSnapshot? closestUpgrade;

  const _StoryShareCard({
    required this.profile,
    required this.summary,
    required this.strongest,
    required this.closestUpgrade,
  });

  @override
  Widget build(BuildContext context) {
    final accent = strongest.currentBand.color;

    return Container(
      width: double.infinity,
      constraints: const BoxConstraints(maxWidth: 320, minHeight: 570),
      padding: const EdgeInsets.all(1.2),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(34),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            accent.withValues(alpha: 0.98),
            const Color(0xFF1D4ED8),
            const Color(0xFFF97316),
          ],
        ),
        boxShadow: [
          BoxShadow(
            color: accent.withValues(alpha: 0.24),
            blurRadius: 24,
            offset: const Offset(0, 16),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(33),
        child: Container(
          decoration: const BoxDecoration(color: Color(0xFF07111F)),
          child: Stack(
            children: [
              Positioned(
                top: -40,
                right: -30,
                child: _GlowOrb(
                  size: 180,
                  colors: [accent.withValues(alpha: 0.34), Colors.transparent],
                ),
              ),
              Positioned(
                bottom: -70,
                left: -20,
                child: _GlowOrb(
                  size: 220,
                  colors: const [Color(0xFF2563EB), Colors.transparent],
                ),
              ),
              Positioned.fill(
                child: ExcludeSemantics(
                  child: CustomPaint(painter: _GridPainter()),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 26, 24, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.10),
                            ),
                          ),
                          child: Text(
                            'ATHLETICS PB STORY'.tr(),
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: 10.5,
                              letterSpacing: 1.0,
                            ),
                          ),
                        ),
                        const Spacer(),
                        Text(
                          profile.name,
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.86),
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 28),
                    Text(
                      strongest.currentBand.name,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 38,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -1.2,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      strongest.record.discipline,
                      style: TextStyle(
                        color: accent,
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      strongest.formattedCurrentMark,
                      style: AppType.metricHero(color: Colors.white),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _StoryChip(
                          label: strongest.benchmark.sport,
                          backgroundColor: Colors.white.withValues(alpha: 0.10),
                          foregroundColor: Colors.white,
                        ),
                        _StoryChip(
                          label: strongest.scoreLabel,
                          backgroundColor: const Color(0xFFEEF2FF),
                          foregroundColor: const Color(0xFF4338CA),
                        ),
                        _StoryChip(
                          label: strongest.benchmark.benchmarkLabel,
                          backgroundColor: Colors.white.withValues(alpha: 0.10),
                          foregroundColor: Colors.white,
                        ),
                      ],
                    ),
                    const SizedBox(height: 28),
                    _StoryMetricPanel(
                      title: 'Nearest Upgrade',
                      value:
                          closestUpgrade?.record.discipline ??
                          strongest.record.discipline,
                      caption: closestUpgrade == null
                          ? 'Already at top visible tier'
                          : '${closestUpgrade!.formattedNextTarget ?? '--'} · ${closestUpgrade!.improvementLabel ?? ''}'
                                .trim(),
                    ),
                    const SizedBox(height: 12),
                    _StoryMetricPanel(
                      title: 'Profile Snapshot',
                      value: '${summary.averageScore} pts',
                      caption:
                          '${summary.missions.length} active focus lanes · ${profile.gender.label}',
                    ),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.10),
                        ),
                      ),
                      child: Text(
                        strongest.mission.subtitle,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.82),
                          fontSize: 13.5,
                          height: 1.45,
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        Icon(
                          Icons.emoji_events_rounded,
                          color: accent,
                          size: 18,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Built in RUNCYRA'.tr(),
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.74),
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StoryMetricPanel extends StatelessWidget {
  final String title;
  final String value;
  final String caption;

  const _StoryMetricPanel({
    required this.title,
    required this.value,
    required this.caption,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: Colors.white.withValues(alpha: 0.10)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.60),
              fontSize: 11.5,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w900,
              fontSize: 22,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            caption,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.72),
              fontSize: 12.5,
              height: 1.35,
            ),
          ),
        ],
      ),
    );
  }
}

class _StoryChip extends StatelessWidget {
  final String label;
  final Color backgroundColor;
  final Color foregroundColor;

  const _StoryChip({
    required this.label,
    required this.backgroundColor,
    required this.foregroundColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: foregroundColor,
          fontWeight: FontWeight.w800,
          fontSize: 11,
        ),
      ),
    );
  }
}

class _GlowOrb extends StatelessWidget {
  final double size;
  final List<Color> colors;

  const _GlowOrb({required this.size, required this.colors});

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(colors: colors),
        ),
      ),
    );
  }
}

class _GridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.black.withValues(alpha: 0.04)
      ..strokeWidth = 1;

    const gap = 26.0;
    for (double x = 0; x < size.width; x += gap) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (double y = 0; y < size.height; y += gap) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _CardStripePainter extends CustomPainter {
  final Color accent;

  _CardStripePainter(this.accent);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = accent.withValues(alpha: 0.035)
      ..strokeWidth = 2;

    for (double y = -40; y < size.height + 40; y += 22) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y + 60), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _CardStripePainter oldDelegate) {
    return oldDelegate.accent != accent;
  }
}

class _TrendPainter extends CustomPainter {
  final List<PerformanceTrendPoint> points;
  final Color accent;

  _TrendPainter(this.points, this.accent);

  @override
  void paint(Canvas canvas, Size size) {
    final axisPaint = Paint()
      ..color = const Color(0xFFE2E8F0)
      ..strokeWidth = 1;
    canvas.drawLine(
      Offset(0, size.height - 10),
      Offset(size.width, size.height - 10),
      axisPaint,
    );

    if (points.isEmpty) return;

    final guidePaint = Paint()
      ..color = accent.withValues(alpha: 0.08)
      ..strokeWidth = 1;
    for (var i = 1; i <= 3; i++) {
      final y = (size.height - 10) * (i / 4);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), guidePaint);
    }

    final path = Path();
    final fillPath = Path();
    for (var i = 0; i < points.length; i++) {
      final point = points[i];
      final dx = points.length == 1
          ? size.width / 2
          : (size.width * i / (points.length - 1));
      final dy =
          (size.height - 20) * (1 - point.normalizedProgress.clamp(0.0, 1.0)) +
          5;
      if (i == 0) {
        path.moveTo(dx, dy);
        fillPath.moveTo(dx, size.height - 10);
        fillPath.lineTo(dx, dy);
      } else {
        path.lineTo(dx, dy);
        fillPath.lineTo(dx, dy);
      }
    }
    fillPath.lineTo(size.width, size.height - 10);
    fillPath.close();

    final fillPaint = Paint()
      ..shader = LinearGradient(
        colors: [
          accent.withValues(alpha: 0.22),
          accent.withValues(alpha: 0.02),
        ],
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
      ).createShader(Offset.zero & size);
    canvas.drawPath(fillPath, fillPaint);

    final linePaint = Paint()
      ..color = accent
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke;
    canvas.drawPath(path, linePaint);

    final dotPaint = Paint()..color = accent;
    for (var i = 0; i < points.length; i++) {
      final point = points[i];
      final dx = points.length == 1
          ? size.width / 2
          : (size.width * i / (points.length - 1));
      final dy =
          (size.height - 20) * (1 - point.normalizedProgress.clamp(0.0, 1.0)) +
          5;
      canvas.drawCircle(Offset(dx, dy), 4.5, dotPaint);
      canvas.drawCircle(Offset(dx, dy), 2.2, Paint()..color = Colors.white);
    }
  }

  @override
  bool shouldRepaint(covariant _TrendPainter oldDelegate) {
    return oldDelegate.points != points || oldDelegate.accent != accent;
  }
}
