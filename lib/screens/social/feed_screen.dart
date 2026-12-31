import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import '../../localization/app_strings.dart';
import '../../services/accessibility_announcer.dart';
import '../../models/social/feed_models.dart';
import '../../services/haptic_service.dart';
import '../../services/preferences/unit_preferences_service.dart';
import '../../services/social/feed_service.dart';
import '../../widgets/effects/tactile_spring_card.dart';
import '../../theme/app_theme.dart';
import '../../theme/app_typography.dart';
import '../../utils/formatters.dart';
import '../../utils/numeric_form_validators.dart';
import '../../widgets/cyra/cyra_focusable_tap.dart';
import '../../widgets/cyra/cyra_refresh_scope.dart';

/// Signature accent of the social feed — Apple / Strava track orange.
const Color _feedAccent = AppTheme.trackOrange;

class FeedScreen extends StatefulWidget {
  const FeedScreen({
    super.key,
    required this.currentUserId,
    this.hideAppBar = false,
  });

  final String currentUserId;
  final bool hideAppBar;

  @override
  State<FeedScreen> createState() => _FeedScreenState();
}

class _FeedScreenState extends State<FeedScreen> {
  final TextEditingController _commentController = TextEditingController();
  StreamSubscription<List<FeedActivityEntry>>? _feedSubscription;
  List<FeedActivityEntry> _allActivities = const [];
  bool _isInitialLoading = true;
  String? _activeCommentActivityId;
  int _selectedFilter = 0; // 0: All, 1: Runs, 2: Favorites
  bool _isRefreshing = false;

  @override
  void initState() {
    super.initState();
    _feedSubscription = FeedService.instance.feedStream.listen((entries) {
      if (!mounted) return;
      setState(() {
        _allActivities = entries;
        _isInitialLoading = false;
      });
    });
    unawaited(_loadInitialFeed());
  }

  Future<void> _loadInitialFeed() async {
    final entries = await FeedService.instance.getFeed();
    if (!mounted) return;
    setState(() {
      _allActivities = entries;
      _isInitialLoading = false;
    });
  }

  @override
  void dispose() {
    _feedSubscription?.cancel();
    _commentController.dispose();
    super.dispose();
  }

  ({List<FeedActivityEntry> filtered, int runCount, int favCount})
  _computeFilteredFeed(List<FeedActivityEntry> all) {
    var runCount = 0;
    var favCount = 0;
    final filtered = _selectedFilter == 0 ? all : <FeedActivityEntry>[];
    for (final entry in all) {
      final isRun = entry.activityType.toLowerCase().contains('run');
      final isFav = entry.kudosCount > 0 || entry.likedByUsers.isNotEmpty;
      if (isRun) runCount++;
      if (isFav) favCount++;
      if (_selectedFilter == 1 && isRun) {
        filtered.add(entry);
      } else if (_selectedFilter == 2 && isFav) {
        filtered.add(entry);
      }
    }
    return (filtered: filtered, runCount: runCount, favCount: favCount);
  }

  Future<void> _handleRefresh() async {
    if (_isRefreshing) return;
    HapticService.selection();
    setState(() => _isRefreshing = true);
    try {
      await FeedService.instance.refreshFromRemote();
    } finally {
      if (mounted) {
        setState(() => _isRefreshing = false);
      }
    }
  }

  Widget _buildFilterStrip({
    required int totalCount,
    required int runCount,
    required int favCount,
  }) {
    final filters = [
      (label: 'All'.tr(context), count: totalCount),
      (label: 'Runs'.tr(context), count: runCount),
      (label: 'Favorites'.tr(context), count: favCount),
    ];

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              role: SemanticsRole.radioGroup,
              container: true,
              explicitChildNodes: true,
              child: Row(
                children: List.generate(filters.length, (i) {
                  final isSelected = _selectedFilter == i;
                  return Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(
                        right: i < filters.length - 1 ? 8 : 0,
                      ),
                      child: CyraFocusableTap(
                        selected: isSelected,
                        inMutuallyExclusiveGroup: true,
                        onTap: () {
                          if (isSelected) return;
                          HapticService.selection();
                          setState(() => _selectedFilter = i);
                        },
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          curve: Curves.easeOutCubic,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? _feedAccent.withValues(alpha: 0.16)
                                : AppTheme.shellSurface,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: isSelected
                                  ? _feedAccent.withValues(alpha: 0.45)
                                  : AppTheme.shellBorder,
                            ),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                filters[i].label,
                                style: TextStyle(
                                  color: isSelected
                                      ? AppTheme.resolveLightForeground(
                                          _feedAccent,
                                          AppTheme.shellBackground,
                                          tintAlpha: 0.16,
                                        )
                                      : AppTheme.shellText,
                                  fontSize: 12,
                                  fontWeight: isSelected
                                      ? FontWeight.w700
                                      : FontWeight.w600,
                                ),
                              ),
                              const SizedBox(width: 5),
                              Text(
                                '${filters[i].count}',
                                style: TextStyle(
                                  color: isSelected
                                      ? AppTheme.resolveLightForeground(
                                          _feedAccent,
                                          AppTheme.shellBackground,
                                          tintAlpha: 0.16,
                                        )
                                      : AppTheme.shellMuted,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  fontFeatures: const [
                                    ui.FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                }),
              ),
            ),
          ),
          if (widget.hideAppBar) ...[
            const SizedBox(width: 8),
            CyraRefreshButton(onRefresh: _handleRefresh, visualSize: 34),
          ],
        ],
      ),
    );
  }

  Widget _buildEmptyState({required bool hasAnyActivities}) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: AppTheme.shellSurface,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: AppTheme.shellBorder),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _feedAccent.withValues(alpha: 0.14),
                  border: Border.all(
                    color: _feedAccent.withValues(alpha: 0.35),
                  ),
                ),
                child: Icon(
                  Icons.people_outline_rounded,
                  size: 26,
                  color: AppTheme.resolveLightForeground(
                    _feedAccent,
                    AppTheme.shellSurface,
                    tintAlpha: 0.14,
                    minRatio: 3.0,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Semantics(
                liveRegion: true,
                child: Text(
                  hasAnyActivities
                      ? 'Nothing in this filter yet'.tr(context)
                      : 'No activities yet.'.tr(),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: AppTheme.shellText,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                (hasAnyActivities
                        ? 'Try switching the filter or showing all activities.'
                        : 'Once you finish a workout or connect friends, activities will appear here.')
                    .tr(context),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppTheme.shellMuted,
                  fontSize: 13,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: AppTheme.elevatedButtonStyleFor(
                    _feedAccent,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onPressed: hasAnyActivities
                      ? () {
                          final total = _allActivities.length;
                          setState(() => _selectedFilter = 0);
                          unawaited(
                            AccessibilityAnnouncer.announce(
                              context,
                              'Showing all {count}'.trWith({
                                'count': '{n} post|{n} posts|{n} posts'
                                    .trPlural(total, context),
                              }, context),
                            ),
                          );
                        }
                      : (_isRefreshing ? null : _handleRefresh),
                  child: Text(
                    (hasAnyActivities
                            ? 'Show all'
                            : (_isRefreshing ? 'Loading...' : 'Refresh feed'))
                        .tr(context),
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFeedBody(BuildContext context) {
    if (_isInitialLoading) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 80),
        children: const [
          _FeedLoadingCard(),
          SizedBox(height: 16),
          _FeedLoadingCard(),
        ],
      );
    }

    final allActivities = _allActivities;
    if (allActivities.isEmpty) {
      return _buildEmptyState(hasAnyActivities: false);
    }

    final computed = _computeFilteredFeed(allActivities);
    final activities = computed.filtered;

    final activeFilterLabel = switch (_selectedFilter) {
      1 => 'Runs'.tr(context),
      2 => 'Favorites'.tr(context),
      _ => 'All'.tr(context),
    };

    return Column(
      children: [
        _buildFilterStrip(
          totalCount: allActivities.length,
          runCount: computed.runCount,
          favCount: computed.favCount,
        ),
        Semantics(
          liveRegion: true,
          container: true,
          label: 'Filter {filter}: {count} shown'.trWith({
            'filter': activeFilterLabel,
            'count': '{n} post|{n} posts|{n} posts'.trPlural(
              activities.length,
              context,
            ),
          }, context),
          child: const SizedBox(width: double.infinity, height: 0),
        ),
        Expanded(
          child: activities.isEmpty
              ? _buildEmptyState(hasAnyActivities: true)
              : RefreshIndicator(
                  color: _feedAccent,
                  backgroundColor: AppTheme.shellSurface,
                  onRefresh: _handleRefresh,
                  child: ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 80),
                    itemCount: activities.length,
                    itemBuilder: (context, index) {
                      final activity = activities[index];
                      return _ActivityCard(
                        activity: activity,
                        currentUserId: widget.currentUserId,
                        commentController: _commentController,
                        isActiveComment:
                            _activeCommentActivityId == activity.id,
                        onCommentTap: () {
                          setState(() {
                            if (_activeCommentActivityId == activity.id) {
                              _activeCommentActivityId = null;
                            } else {
                              _activeCommentActivityId = activity.id;
                            }
                          });
                        },
                        onSendComment: (text) async {
                          await FeedService.instance.addComment(
                            activity.id,
                            text,
                          );
                          _commentController.clear();
                          if (mounted) {
                            setState(() {
                              _activeCommentActivityId = null;
                            });
                          }
                        },
                      );
                    },
                  ),
                ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.hideAppBar) {
      return CyraRefreshScope(
        onRefresh: _handleRefresh,
        child: _buildFeedBody(context),
      );
    }

    return CyraRefreshScope(
      onRefresh: _handleRefresh,
      child: Scaffold(
        backgroundColor: AppTheme.shellBackground,
        appBar: AppBar(
          backgroundColor: AppTheme.shellBackground,
          foregroundColor: AppTheme.shellText,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          title: Semantics(
            header: true,
            headingLevel: 1,
            child: Text(
              'Activity Feed'.tr(),
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                color: AppTheme.shellText,
              ),
            ),
          ),
          centerTitle: true,
          actions: [
            CyraRefreshButton(onRefresh: _handleRefresh, visualSize: 36),
            const SizedBox(width: 8),
          ],
        ),
        body: _buildFeedBody(context),
      ),
    );
  }
}

class _AccessibleCommentComposer extends StatefulWidget {
  const _AccessibleCommentComposer({
    required this.controller,
    required this.onSubmit,
  });

  final TextEditingController controller;
  final VoidCallback onSubmit;

  @override
  State<_AccessibleCommentComposer> createState() =>
      _AccessibleCommentComposerState();
}

class _AccessibleCommentComposerState
    extends State<_AccessibleCommentComposer> {
  final FocusNode _focusNode = FocusNode();
  String? _errorText;

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  void _trySend() {
    if (widget.controller.text.trim().isEmpty) {
      final err = 'Please enter a comment before sending.'.tr(context);
      setState(() => _errorText = err);
      NumericFormValidators.reportError(context, err, focusNode: _focusNode);
      return;
    }
    if (_errorText != null) {
      setState(() => _errorText = null);
    }
    widget.onSubmit();
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: TextField(
            controller: widget.controller,
            focusNode: _focusNode,
            textInputAction: TextInputAction.send,
            onSubmitted: (_) => _trySend(),
            onChanged: (value) {
              if (_errorText != null && value.trim().isNotEmpty) {
                setState(() => _errorText = null);
              }
            },
            style: const TextStyle(color: AppTheme.shellText, fontSize: 13),
            decoration: InputDecoration(
              labelText: 'Write a comment...'.tr(context),
              hintText: 'Write a comment...'.tr(context),
              errorText: _errorText,
              errorMaxLines: 2,
              hintStyle: AppTheme.lightHintStyle(fontSize: 13),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 10,
              ),
              filled: true,
              fillColor: AppTheme.shellSurface,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide(color: AppTheme.inputBorderColor),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide(color: AppTheme.inputBorderColor),
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        IconButton(
          tooltip: 'Send'.tr(context),
          onPressed: _trySend,
          icon: const Icon(Icons.send_rounded, color: _feedAccent),
          style: IconButton.styleFrom(
            backgroundColor: AppTheme.shellSurface,
            padding: const EdgeInsets.all(10),
          ),
          constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
        ),
      ],
    );
  }
}

class _ActivityCard extends StatelessWidget {
  const _ActivityCard({
    required this.activity,
    required this.currentUserId,
    required this.commentController,
    required this.isActiveComment,
    required this.onCommentTap,
    required this.onSendComment,
  });

  final FeedActivityEntry activity;
  final String currentUserId;
  final TextEditingController commentController;
  final bool isActiveComment;
  final VoidCallback onCommentTap;
  final ValueChanged<String> onSendComment;

  String _formatDuration(Duration d) => RunCyraFormatters.formatDuration(d);

  String _formatPace(double distanceKm, Duration duration) {
    if (distanceKm <= 0) return '-';
    return RunCyraFormatters.formatPaceSeconds(
      duration.inSeconds / distanceKm,
      fallback: '-',
      includeUnit: true,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isLiked = activity.likedByUsers.contains(currentUserId);
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: AppTheme.shellSurface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: Colors.black.withValues(alpha: 0.06),
          width: 0.8,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // User Header
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Builder(
                    builder: (context) {
                      final safeAvatarUrl = FeedActivityEntry.sanitizeAvatarUrl(
                        activity.userAvatarUrl,
                      );
                      return Container(
                        width: 44,
                        height: 44,
                        padding: const EdgeInsets.all(2),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: _feedAccent.withValues(alpha: 0.45),
                            width: 1.8,
                          ),
                        ),
                        child: CircleAvatar(
                          radius: 19,
                          backgroundImage: safeAvatarUrl != null
                              ? ResizeImage(
                                  NetworkImage(safeAvatarUrl),
                                  width: 120,
                                  height: 120,
                                )
                              : null,
                          backgroundColor: const Color(
                            0xFFFF5E3A,
                          ).withValues(alpha: 0.14),
                          child: safeAvatarUrl == null
                              ? Icon(
                                  Icons.person,
                                  color: AppTheme.resolveLightForeground(
                                    AppTheme.trackOrange,
                                    AppTheme.shellSurface,
                                    tintAlpha: 0.14,
                                    minRatio: 3.0,
                                  ),
                                  size: 18,
                                )
                              : null,
                        ),
                      );
                    },
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          activity.userName,
                          style: const TextStyle(
                            color: AppTheme.shellText,
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                            letterSpacing: -0.3,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _timeAgo(activity.timestamp),
                          style: const TextStyle(
                            color: AppTheme.shellMuted,
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFF5E3A).withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: const Color(0xFFFF5E3A).withValues(alpha: 0.25),
                        width: 0.8,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          activity.activityType == 'cycling'
                              ? Icons.directions_bike_rounded
                              : Icons.directions_run_rounded,
                          size: 13,
                          color: AppTheme.resolveLightForeground(
                            AppTheme.trackOrange,
                            AppTheme.shellSurface,
                            tintAlpha: 0.12,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          (activity.activityType == 'cycling'
                                  ? 'Cycling'
                                  : 'Running')
                              .tr(),
                          style: TextStyle(
                            color: AppTheme.resolveLightForeground(
                              AppTheme.trackOrange,
                              AppTheme.shellSurface,
                              tintAlpha: 0.12,
                            ),
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.3,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // Activity Info Body
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(
                    header: true,
                    headingLevel: 2,
                    child: Text(
                      activity.title,
                      style: const TextStyle(
                        color: AppTheme.shellText,
                        fontWeight: FontWeight.w700,
                        fontSize: 16,
                        letterSpacing: -0.3,
                      ),
                    ),
                  ),
                  if (activity.highlightBadge != null &&
                      activity.highlightBadge!.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF248A3D).withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: const Color(
                            0xFF248A3D,
                          ).withValues(alpha: 0.28),
                        ),
                      ),
                      child: Text(
                        activity.highlightBadge!,
                        style: TextStyle(
                          color: AppTheme.resolveLightForeground(
                            const Color(0xFF248A3D),
                            AppTheme.shellSurface,
                            tintAlpha: 0.12,
                          ),
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  // Telemetry Stat Well
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.shellBackground,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: Colors.black.withValues(alpha: 0.06),
                        width: 0.8,
                      ),
                    ),
                    child: ValueListenableBuilder<bool>(
                      valueListenable:
                          UnitPreferencesService.instance.isImperialNotifier,
                      builder: (context, isImperial, _) {
                        final units = UnitPreferencesService.instance;
                        final hasTonnage =
                            activity.tonnageKg != null &&
                            activity.tonnageKg! > 0;
                        return Row(
                          children: [
                            if (hasTonnage)
                              _StatItem(
                                label: 'Volume'.tr(context),
                                value: units.formatWeight(
                                  activity.tonnageKg!,
                                  decimals: 0,
                                ),
                              )
                            else
                              _StatItem(
                                label: 'Distance'.tr(),
                                value: units.formatDistance(
                                  activity.distanceKm,
                                  decimals: 2,
                                ),
                              ),
                            _StatItem(
                              label: 'Time'.tr(),
                              value: _formatDuration(activity.duration),
                            ),
                            _StatItem(
                              label: hasTonnage
                                  ? 'Type'.tr(context)
                                  : 'Avg Pace'.tr(),
                              value: hasTonnage
                                  ? 'Strength'.tr(context)
                                  : (!isImperial &&
                                            activity.averagePaceLabel != null
                                        ? activity.averagePaceLabel!
                                        : _formatPace(
                                            activity.distanceKm,
                                            activity.duration,
                                          )),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 14),
            Divider(height: 1, color: Colors.black.withValues(alpha: 0.08)),

            // Kudos & Comment Bar
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                children: [
                  // Kudos Button with Spring Physics
                  Semantics(
                    toggled: isLiked,
                    child: TactileSpringCard(
                      onTap: () {
                        HapticService.selection();
                        FeedService.instance.toggleKudos(
                          activity.id,
                          currentUserId,
                        );
                      },
                      borderRadius: 12,
                      glowColor: _feedAccent,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: isLiked
                              ? _feedAccent.withValues(alpha: 0.12)
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: isLiked
                                ? _feedAccent.withValues(alpha: 0.32)
                                : Colors.transparent,
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              isLiked
                                  ? Icons.thumb_up_rounded
                                  : Icons.thumb_up_outlined,
                              size: 18,
                              color: isLiked
                                  ? AppTheme.resolveLightForeground(
                                      _feedAccent,
                                      AppTheme.shellSurface,
                                      tintAlpha: 0.12,
                                    )
                                  : AppTheme.shellMuted,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              '{n} Kudos|{n} Kudos|{n} Kudos'.trPlural(
                                activity.kudosCount,
                              ),
                              style: TextStyle(
                                color: isLiked
                                    ? AppTheme.resolveLightForeground(
                                        _feedAccent,
                                        AppTheme.shellSurface,
                                        tintAlpha: 0.12,
                                      )
                                    : AppTheme.shellMuted,
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                                fontFeatures: const [
                                  ui.FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),

                  // Comment Trigger with Spring Physics
                  TactileSpringCard(
                    onTap: () {
                      HapticService.selection();
                      onCommentTap();
                    },
                    borderRadius: 12,
                    glowColor: AppTheme.shellBorder,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.chat_bubble_outline_rounded,
                            size: 18,
                            color: AppTheme.shellMuted,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            '{n} Comment|{n} Comments|{n} Comments'.trPlural(
                              activity.comments.length,
                            ),
                            style: const TextStyle(
                              color: AppTheme.shellMuted,
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                              fontFeatures: [ui.FontFeature.tabularFigures()],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Comments Section
            if (activity.comments.isNotEmpty || isActiveComment) ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                color: AppTheme.shellBackground,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ...activity.comments.map(
                      (comment) => Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text.rich(
                          TextSpan(
                            children: [
                              TextSpan(
                                text: '${'Friend'.tr()}  ',
                                style: TextStyle(
                                  color: AppTheme.resolveLightForeground(
                                    AppTheme.trackOrange,
                                    AppTheme.shellBackground,
                                  ),
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13,
                                ),
                              ),
                              TextSpan(
                                text: comment,
                                style: const TextStyle(
                                  color: AppTheme.shellText,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    if (isActiveComment) ...[
                      const SizedBox(height: 8),
                      _AccessibleCommentComposer(
                        controller: commentController,
                        onSubmit: () {
                          HapticService.success();
                          onSendComment(commentController.text);
                        },
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  String _timeAgo(DateTime dateTime) {
    final diff = DateTime.now().difference(dateTime);
    if (diff.inDays > 365) return '${(diff.inDays / 365).floor()}y ago';
    if (diff.inDays > 30) return '${(diff.inDays / 30).floor()}mo ago';
    if (diff.inDays > 0) return '${diff.inDays}d ago';
    if (diff.inHours > 0) return '${diff.inHours}h ago';
    if (diff.inMinutes > 0) return '${diff.inMinutes}m ago';
    return 'just now'.tr();
  }
}

class _StatItem extends StatelessWidget {
  const _StatItem({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label.tr(), style: AppType.eyebrow(color: AppTheme.shellMuted)),
          const SizedBox(height: 4),
          Text(
            value.tr(),
            style: AppType.metricSmall(
              color: AppTheme.shellText,
            ).copyWith(fontFeatures: const [ui.FontFeature.tabularFigures()]),
          ),
        ],
      ),
    );
  }
}

class _FeedLoadingCard extends StatelessWidget {
  const _FeedLoadingCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 180,
      decoration: BoxDecoration(
        color: AppTheme.shellSurface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: Colors.black.withValues(alpha: 0.06),
          width: 0.8,
        ),
      ),
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: const BoxDecoration(
                  color: AppTheme.shellSurfaceAlt,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 120,
                    height: 12,
                    decoration: BoxDecoration(
                      color: AppTheme.shellSurfaceAlt,
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Container(
                    width: 72,
                    height: 10,
                    decoration: BoxDecoration(
                      color: AppTheme.shellBackground,
                      borderRadius: BorderRadius.circular(5),
                    ),
                  ),
                ],
              ),
            ],
          ),
          const Spacer(),
          Container(
            width: double.infinity,
            height: 54,
            decoration: BoxDecoration(
              color: AppTheme.shellBackground,
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        ],
      ),
    );
  }
}
