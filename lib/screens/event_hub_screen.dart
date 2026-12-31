import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:intl/intl.dart';

import '../localization/app_strings.dart';
import '../models/event_hub_models.dart';
import '../models/top_list_entry.dart';
import '../models/training_session.dart';
import '../models/meet_data.dart';
import '../services/event_hub_service.dart';
import '../services/haptic_service.dart';
import '../services/meet_calendar_service.dart';
import '../services/push_notification_handler.dart';
import '../widgets/cyra/cyra.dart';
import 'athlete_spotlight_screen.dart';

class EventHubScreen extends StatefulWidget {
  const EventHubScreen({
    super.key,
    this.entries = const [],
    this.scheduledSessions = const [],
    this.discipline = 'Running',
  });

  final List<TopListEntry> entries;
  final List<TrainingSession> scheduledSessions;
  final String discipline;

  @override
  State<EventHubScreen> createState() => _EventHubScreenState();
}

class _EventHubScreenState extends State<EventHubScreen> {
  static const String _followedAthletesKey = 'athletics_followed_athletes_v1';
  static const String _trackedVenuesKey = 'athletics_tracked_venues_v1';

  final EventHubService _eventHubService = const EventHubService();
  final MeetCalendarService _meetCalendarService = const MeetCalendarService();

  Set<String> _followedAthleteIds = <String>{};
  Set<String> _trackedVenues = <String>{};
  Set<String> _alerts = <String>{};
  List<MeetData> _meets = <MeetData>[];
  bool _isLoadingPrefs = true;

  int _activeTab = 0; // 0: Lanes & Signals, 1: Meet Calendar
  bool _filterByDiscipline = false;

  @override
  void initState() {
    super.initState();
    _restorePreferences();
  }

  Future<void> _restorePreferences() async {
    final prefs = await SharedPreferences.getInstance();
    final athletes = prefs.getStringList(_followedAthletesKey) ?? <String>[];
    final venues = prefs.getStringList(_trackedVenuesKey) ?? <String>[];
    final alertsList = await _meetCalendarService.getAlerts();

    // Anchor meets list to current time
    final now = DateTime.now();
    final meets = await _meetCalendarService.fetchMeets(now);

    if (!mounted) {
      return;
    }
    setState(() {
      _followedAthleteIds = athletes.toSet();
      _trackedVenues = venues.toSet();
      _alerts = alertsList.toSet();
      _meets = meets;
      _isLoadingPrefs = false;
    });
  }

  EventHubSnapshot? _cachedSnapshot;
  List<TopListEntry>? _cachedEntriesRef;
  int _cachedEntriesLen = -1;
  List<TrainingSession>? _cachedSessionsRef;
  int _cachedSessionsLen = -1;
  Set<String>? _cachedFollowedIds;
  Set<String>? _cachedTrackedVenues;
  String? _cachedDiscipline;

  EventHubSnapshot get _snapshot {
    if (_cachedSnapshot != null &&
        identical(_cachedEntriesRef, widget.entries) &&
        _cachedEntriesLen == widget.entries.length &&
        identical(_cachedSessionsRef, widget.scheduledSessions) &&
        _cachedSessionsLen == widget.scheduledSessions.length &&
        identical(_cachedFollowedIds, _followedAthleteIds) &&
        identical(_cachedTrackedVenues, _trackedVenues) &&
        _cachedDiscipline == widget.discipline) {
      return _cachedSnapshot!;
    }
    _cachedEntriesRef = widget.entries;
    _cachedEntriesLen = widget.entries.length;
    _cachedSessionsRef = widget.scheduledSessions;
    _cachedSessionsLen = widget.scheduledSessions.length;
    _cachedFollowedIds = _followedAthleteIds;
    _cachedTrackedVenues = _trackedVenues;
    _cachedDiscipline = widget.discipline;
    final built = _eventHubService.build(
      entries: widget.entries,
      followedAthleteIds: _followedAthleteIds,
      trackedVenues: _trackedVenues,
      discipline: widget.discipline,
      scheduledSessions: widget.scheduledSessions,
    );
    _cachedSnapshot = built;
    return built;
  }

  Future<void> _toggleTrackedVenue(String venue) async {
    HapticService.selection();
    final prefs = await SharedPreferences.getInstance();
    final venues = Set<String>.from(
      prefs.getStringList(_trackedVenuesKey) ?? <String>[],
    );
    final wasTracked = venues.contains(venue);
    if (wasTracked) {
      venues.remove(venue);
    } else {
      venues.add(venue);
    }
    await prefs.setStringList(_trackedVenuesKey, venues.toList()..sort());
    if (!mounted) {
      return;
    }
    setState(() {
      _trackedVenues = venues;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          wasTracked
              ? 'Removed meet from event hub'.tr()
              : 'Added meet to event hub'.tr(),
        ),
      ),
    );
  }

  Future<void> _toggleFollowedAthlete(TopListEntry entry) async {
    HapticService.selection();
    final prefs = await SharedPreferences.getInstance();
    final athletes = Set<String>.from(
      prefs.getStringList(_followedAthletesKey) ?? <String>[],
    );
    final wasFollowed = athletes.contains(entry.athleteId);
    if (wasFollowed) {
      athletes.remove(entry.athleteId);
    } else {
      athletes.add(entry.athleteId);
    }
    await prefs.setStringList(_followedAthletesKey, athletes.toList()..sort());
    if (!mounted) {
      return;
    }
    setState(() {
      _followedAthleteIds = athletes;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          wasFollowed
              ? 'Removed from athlete watchlist'.tr()
              : 'Added to athlete watchlist'.tr(),
        ),
      ),
    );
  }

  Future<void> _toggleMeetAlert(String meetId) async {
    HapticService.selection();
    final isSet = await _meetCalendarService.toggleAlert(meetId);
    bool scheduled = false;
    bool effectiveIsSet = isSet;
    if (isSet) {
      final meets = _meetCalendarService.getMeets(DateTime.now());
      for (final meet in meets) {
        if (meet.id == meetId) {
          scheduled = await PushNotificationHandler.instance
              .scheduleMeetReminder(meet.id, meet.name, meet.date);
          break;
        }
      }
      if (!scheduled) {
        // Revert persisted toggle so UI and OS notification state stay consistent
        await _meetCalendarService.toggleAlert(meetId);
        effectiveIsSet = false;
      }
    } else {
      await PushNotificationHandler.instance.cancelMeetReminder(meetId);
    }
    final alertsList = await _meetCalendarService.getAlerts();
    if (!mounted) {
      return;
    }
    setState(() {
      _alerts = alertsList.toSet();
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          isSet
              ? (scheduled
                    ? 'Reminder alert set for this meet'.tr()
                    : '${'Notifications'.tr()}: ${'Unavailable'.tr()}')
              : (effectiveIsSet
                    ? 'Reminder alert set for this meet'.tr()
                    : 'Removed reminder alert for this meet'.tr()),
        ),
      ),
    );
  }

  Future<void> _openAthleteSpotlight(EventHubEventCard card) async {
    TopListEntry? entry;
    for (final item in widget.entries) {
      if (item.athleteId == card.athleteId && item.venue == card.venue) {
        entry = item;
        break;
      }
    }
    entry ??= widget.entries.cast<TopListEntry?>().firstWhere(
      (item) => item?.athleteId == card.athleteId,
      orElse: () => null,
    );
    if (entry == null) {
      return;
    }
    await Navigator.of(context).push(
      cyraPageRoute<void>(
        routeName: '/athlete_spotlight_screen',
        title: 'Athlete Spotlight',
        builder: (context) => AthleteSpotlightScreen(entry: entry!),
      ),
    );
    await _restorePreferences();
  }

  @override
  Widget build(BuildContext context) {
    return CyraScaffold(
      routeTitle: 'Event Hub',
      onRefresh: _restorePreferences,
      body: _isLoadingPrefs
          ? SafeArea(
              child: Center(
                child: Semantics(
                  liveRegion: true,
                  child: CircularProgressIndicator(
                    semanticsLabel: 'Loading'.tr(),
                  ),
                ),
              ),
            )
          : Builder(
              builder: (context) {
                final snapshot = _snapshot;
                return RefreshIndicator(
                  onRefresh: _restorePreferences,
                  child: CustomScrollView(
                    physics: AppMotion.bouncingScroll,
                    slivers: [
                      CyraSliverNavigationBar(
                        largeTitle: 'Event Hub'.tr(),
                        eyebrow: widget.discipline.toUpperCase(),
                        onRefresh: _restorePreferences,
                        actions: [
                          Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: CyraBadge(
                              label: widget.discipline,
                              accent: AppTheme.goldAccent,
                            ),
                          ),
                        ],
                        bottom: PreferredSize(
                          preferredSize: const Size.fromHeight(56),
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                            child: _buildTabSelector(),
                          ),
                        ),
                      ),
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(16, 14, 16, 36),
                        sliver: SliverList(
                          delegate: SliverChildListDelegate.fixed([
                            if (_activeTab == 0) ...<Widget>[
                              _buildHero(snapshot),
                              if (snapshot.raceRunway != null) ...<Widget>[
                                const SizedBox(height: 18),
                                _buildRunway(snapshot.raceRunway!),
                              ],
                              const SizedBox(height: 18),
                              _buildSignals(snapshot),
                              const SizedBox(height: 18),
                              _buildEventBoard(snapshot),
                            ] else ...<Widget>[_buildMeetCalendarTab()],
                          ]),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
    );
  }

  Widget _buildTabSelector() {
    return CyraSegmentedControl<int>(
      selectedValue: _activeTab,
      accent: AppTheme.blueAccent,
      items: [
        CyraSegmentItem(
          value: 0,
          label: 'Lanes & Signals'.tr(),
          icon: Icons.alt_route_rounded,
        ),
        CyraSegmentItem(
          value: 1,
          label: 'Meet Calendar'.tr(),
          icon: Icons.calendar_month_rounded,
        ),
      ],
      onChanged: (tabIndex) {
        setState(() => _activeTab = tabIndex);
      },
    );
  }

  Widget _buildHero(EventHubSnapshot snapshot) {
    return CyraCard(
      elevation: CyraElevation.e2,
      glow: AppTheme.cyanAccent,
      padding: const EdgeInsets.all(22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: [
              CyraBadge(
                label: 'LIVE RADAR'.tr(),
                accent: AppTheme.cyanAccent,
                isLive: snapshot.liveResultCount > 0,
              ),
              const Spacer(),
              CyraBadge(label: widget.discipline, accent: AppTheme.goldAccent),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            snapshot.headline.tr(),
            style: const TextStyle(
              color: AppTheme.shellText,
              fontSize: 26,
              fontWeight: FontWeight.w900,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            snapshot.summary.tr(),
            style: TextStyle(
              color: AppTheme.shellMuted,
              height: 1.45,
              fontSize: 14,
            ),
          ),
          const SizedBox(height: 18),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: <Widget>[
              _metric(
                title: 'Tracked meets'.tr(),
                value: '${snapshot.trackedCount}',
                detail: '${snapshot.watchlistCarryCount} watchlist carry',
                accent: AppTheme.cyanAccent,
              ),
              _metric(
                title: 'Race runway'.tr(),
                value: '${snapshot.raceRunwayCount}',
                detail: snapshot.nextCheckLabel,
                accent: AppTheme.goldAccent,
              ),
              _metric(
                title: 'Live now'.tr(),
                value: '${snapshot.liveResultCount}',
                detail: snapshot.featuredVenue,
                accent: AppTheme.purpleAccent,
              ),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: AppTheme.cyanAccent.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: AppTheme.cyanAccent.withValues(alpha: 0.22),
              ),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.radar_rounded,
                  color: AppTheme.accessibleCyan,
                  size: 18,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    snapshot.alertHeadline.tr(),
                    style: const TextStyle(
                      color: AppTheme.shellText,
                      fontSize: 13,
                      height: 1.4,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRunway(EventHubRaceRunway runway) {
    return CyraCard(
      elevation: CyraElevation.e2,
      glow: AppTheme.goldAccent,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    CyraBadge(
                      label: 'RACE RUNWAY'.tr(),
                      accent: AppTheme.goldAccent,
                      compact: true,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      runway.title,
                      style: const TextStyle(
                        color: AppTheme.shellText,
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
              ),
              CyraBadge(
                label: runway.countdownLabel,
                accent: AppTheme.goldAccent,
              ),
            ],
          ),
          const SizedBox(height: 12),
          CyraBadge(label: runway.surfaceLabel, accent: AppTheme.cyanAccent),
          const SizedBox(height: 12),
          Text(
            runway.summary,
            style: TextStyle(
              color: AppTheme.shellMuted,
              height: 1.42,
              fontSize: 14,
            ),
          ),
          const SizedBox(height: 16),
          _line(
            icon: Icons.restaurant_rounded,
            accent: AppTheme.greenAccent,
            text: runway.fuelCue,
          ),
          const SizedBox(height: 10),
          _line(
            icon: Icons.flag_rounded,
            accent: AppTheme.goldAccent,
            text: runway.executionCue,
          ),
          const SizedBox(height: 10),
          ...runway.checklist.map(
            (item) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _line(
                icon: Icons.check_circle_rounded,
                accent: AppTheme.cyanAccent,
                text: item,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSignals(EventHubSnapshot snapshot) {
    final tracked = snapshot.events.where((event) => event.isTracked).toList();
    final freshest = snapshot.events.isEmpty ? null : snapshot.events.first;
    return CyraCard(
      elevation: CyraElevation.e1,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          CyraSectionHeader(
            title: 'Meet signal board'.tr(),
            subtitle: 'TELEMETRY',
            accent: AppTheme.cyanAccent,
          ),
          const SizedBox(height: 6),
          Text(
            tracked.isNotEmpty
                ? 'Tracked venues and followed athletes should create specific reasons to return, not just more rows in a ranking.'
                : 'Turn one or two venues into real return lanes and let the athletics layer remember what matters for you.'
                      .tr(),
            style: TextStyle(
              color: AppTheme.shellMuted,
              height: 1.4,
              fontSize: 13.5,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: <Widget>[
              Expanded(
                child: _metric(
                  title: 'Tracked lanes'.tr(),
                  value: '${tracked.length}',
                  detail: tracked.isEmpty
                      ? 'No meet pinned yet'.tr()
                      : tracked.first.venue,
                  accent: AppTheme.cyanAccent,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _metric(
                  title: 'Freshest signal'.tr(),
                  value: freshest?.latestDateLabel ?? '--',
                  detail: freshest?.signalLabel ?? 'No signal'.tr(),
                  accent: AppTheme.goldAccent,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildEventBoard(EventHubSnapshot snapshot) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        CyraSectionHeader(
          title: 'Tracked meet lanes'.tr(),
          subtitle: 'CIRCUITS',
          accent: AppTheme.cyanAccent,
        ),
        const SizedBox(height: 6),
        Text(
          'Each card should answer one question fast: is this venue worth another check, and why now?'
              .tr(),
          style: TextStyle(
            color: AppTheme.shellMuted,
            height: 1.4,
            fontSize: 13.5,
          ),
        ),
        const SizedBox(height: 14),
        ...snapshot.events.map(_buildEventCard),
      ],
    );
  }

  Widget _buildEventCard(EventHubEventCard event) {
    final entry =
        widget.entries.cast<TopListEntry?>().firstWhere(
          (item) =>
              item?.athleteId == event.athleteId && item?.venue == event.venue,
          orElse: () => null,
        ) ??
        widget.entries.cast<TopListEntry?>().firstWhere(
          (item) => item?.athleteId == event.athleteId,
          orElse: () => null,
        );
    final isFollowed = entry != null
        ? _followedAthleteIds.contains(entry.athleteId)
        : event.isFollowed;
    final isTracked = _trackedVenues.contains(event.venue) || isFollowed;

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: CyraCard(
        elevation: isTracked ? CyraElevation.e2 : CyraElevation.e1,
        glow: isTracked ? AppTheme.cyanAccent : null,
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        event.venue,
                        style: const TextStyle(
                          color: AppTheme.shellText,
                          fontSize: 20,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${event.headlineAthlete} • ${event.markLabel} • ${event.countryCode}',
                        style: TextStyle(
                          color: AppTheme.shellMuted,
                          fontWeight: FontWeight.w700,
                          fontSize: 13.5,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                CyraBadge(
                  label: event.returnWindowLabel,
                  accent: AppTheme.purpleAccent,
                  compact: true,
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                CyraBadge(
                  label: event.resultsLabel,
                  accent: AppTheme.cyanAccent,
                  compact: true,
                ),
                CyraBadge(
                  label: event.signalLabel,
                  accent: AppTheme.goldAccent,
                  compact: true,
                ),
                CyraBadge(
                  label: event.latestDateLabel,
                  accent: AppTheme.shellMuted,
                  compact: true,
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              event.reason,
              style: TextStyle(
                color: AppTheme.shellMuted,
                height: 1.4,
                fontSize: 13.5,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              event.nextActionLine,
              style: const TextStyle(
                color: AppTheme.shellText,
                height: 1.4,
                fontWeight: FontWeight.w600,
                fontSize: 13.5,
              ),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                if (entry != null)
                  CyraButton(
                    onPressed: () => _openAthleteSpotlight(event),
                    icon: Icons.person_search_rounded,
                    label: 'Open athlete'.tr(),
                    variant: CyraButtonVariant.ghost,
                    accent: AppTheme.cyanAccent,
                    compact: true,
                  ),
                CyraButton(
                  onPressed: entry == null
                      ? null
                      : () => _toggleFollowedAthlete(entry),
                  icon: isFollowed
                      ? Icons.favorite_rounded
                      : Icons.favorite_border_rounded,
                  label: isFollowed
                      ? 'Following athlete'.tr()
                      : 'Follow athlete'.tr(),
                  toggled: isFollowed,
                  variant: isFollowed
                      ? CyraButtonVariant.primary
                      : CyraButtonVariant.ghost,
                  accent: isFollowed
                      ? AppTheme.goldAccent
                      : AppTheme.shellMuted,
                  compact: true,
                ),
                CyraButton(
                  onPressed: () => _toggleTrackedVenue(event.venue),
                  icon: isTracked
                      ? Icons.check_circle_rounded
                      : Icons.add_location_alt_rounded,
                  label: isTracked ? 'Tracked venue'.tr() : 'Track venue'.tr(),
                  toggled: isTracked,
                  variant: isTracked
                      ? CyraButtonVariant.primary
                      : CyraButtonVariant.ghost,
                  accent: isTracked
                      ? AppTheme.greenAccent
                      : AppTheme.shellMuted,
                  compact: true,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // --- MEET CALENDAR TAB ---

  Widget _buildMeetCalendarTab() {
    final now = DateTime.now();
    var filteredMeets = _meets;
    if (_filterByDiscipline) {
      filteredMeets = _meets
          .where((meet) => meet.events.contains(widget.discipline))
          .toList();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        _buildFilterHeader(),
        const SizedBox(height: 14),
        if (filteredMeets.isEmpty)
          Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 40),
              child: Semantics(
                liveRegion: true,
                child: Text(
                  'No meets matching filters found.'.tr(),
                  style: const TextStyle(
                    color: AppTheme.shellMuted,
                    fontSize: 16,
                  ),
                ),
              ),
            ),
          )
        else
          ...filteredMeets.map((meet) => _buildMeetCalendarCard(meet, now)),
      ],
    );
  }

  Widget _buildFilterHeader() {
    return CyraCard(
      tone: CyraCardTone.dark,
      elevation: CyraElevation.e1,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      child: Row(
        children: <Widget>[
          const Icon(
            Icons.filter_list_rounded,
            color: AppTheme.cyanAccent,
            size: 22,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'Show only matches for: {discipline}'.trWith({
                'discipline': widget.discipline,
              }),
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
                fontSize: 13.5,
              ),
            ),
          ),
          Semantics(
            label: 'Show only matches for: {discipline}'.trWith({
              'discipline': widget.discipline,
            }),
            child: Switch.adaptive(
              activeThumbColor: AppTheme.cyanAccent,
              value: _filterByDiscipline,
              onChanged: (val) {
                setState(() {
                  _filterByDiscipline = val;
                });
              },
            ),
          ),
        ],
      ),
    );
  }

  static final DateFormat _dfShortMeetDate = DateFormat('EEE, d. MMM');
  static final DateFormat _dfFullMeetDate = DateFormat('EEEE, d. MMMM yyyy');

  Widget _buildMeetCalendarCard(MeetData meet, DateTime now) {
    final hasAlert = _alerts.contains(meet.id);
    final hasMyDiscipline = meet.events.contains(widget.discipline);
    final dateStr = _dfShortMeetDate.format(meet.date);

    // Determine status label & color
    String statusLabel = '';
    Color statusColor = AppTheme.shellMuted;
    if (meet.isLive(now)) {
      statusLabel = 'Live Today'.tr();
      statusColor = AppTheme.purpleAccent;
    } else if (meet.isCompleted(now)) {
      statusLabel = 'Completed'.tr();
      statusColor = Colors.white30;
    } else {
      final days = meet.date.difference(now).inDays;
      statusLabel = days <= 1
          ? 'Tomorrow'.tr()
          : 'T-{days} days'.trWith({'days': days});
      statusColor = AppTheme.greenAccent;
    }

    // Determine tier badge color
    Color tierColor = AppTheme.cyanAccent;
    if (meet.tier == MeetTier.diamondLeague) {
      tierColor = AppTheme.cyanAccent;
    } else if (meet.tier == MeetTier.continentalTourGold) {
      tierColor = AppTheme.goldAccent;
    } else if (meet.tier == MeetTier.nationalChampionship) {
      tierColor = AppTheme.primaryRed;
    } else {
      tierColor = AppTheme.shellMuted;
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: CyraCard(
        elevation: meet.isLive(now) ? CyraElevation.e2 : CyraElevation.e1,
        glow: meet.isLive(now)
            ? AppTheme.purpleAccent
            : (hasAlert ? AppTheme.goldAccent : null),
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Expanded(
                  child: CyraFocusableTap(
                    useMaterialInk: true,
                    expand: true,
                    borderRadius: BorderRadius.circular(12),
                    onTap: () {
                      HapticService.selection();
                      _showMeetDetailSheet(meet);
                    },
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          children: [
                            CyraBadge(
                              label: meet.tier.displayName.toUpperCase(),
                              accent: tierColor,
                              compact: true,
                            ),
                            const SizedBox(width: 8),
                            CyraBadge(
                              label: statusLabel,
                              accent: statusColor,
                              isLive: meet.isLive(now),
                              compact: true,
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(
                          meet.name,
                          style: const TextStyle(
                            color: AppTheme.shellText,
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${meet.venue} • ${meet.countryCode}',
                          style: TextStyle(
                            color: AppTheme.shellMuted,
                            fontWeight: FontWeight.w600,
                            fontSize: 12.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      dateStr,
                      style: const TextStyle(
                        color: AppTheme.shellText,
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Semantics(
                      toggled: hasAlert,
                      child: IconButton(
                        tooltip: 'Notifications'.tr(),
                        onPressed: meet.isCompleted(now)
                            ? null
                            : () {
                                HapticService.selection();
                                _toggleMeetAlert(meet.id);
                              },
                        icon: Icon(
                          hasAlert
                              ? Icons.notifications_active_rounded
                              : Icons.notifications_none_rounded,
                          color: hasAlert
                              ? AppTheme.goldAccent
                              : AppTheme.shellMuted,
                          size: 22,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                if (hasMyDiscipline) ...[
                  CyraBadge(
                    label: 'Contains {discipline}'.trWith({
                      'discipline': widget.discipline,
                    }),
                    icon: Icons.star_rounded,
                    accent: AppTheme.greenAccent,
                    compact: true,
                  ),
                  const SizedBox(width: 8),
                ],
                Text(
                  '{n} discipline scheduled|{n} disciplines scheduled|{n} disciplines scheduled'
                      .trPlural(meet.events.length),
                  style: TextStyle(
                    color: AppTheme.shellMuted,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const Spacer(),
                Text(
                  'View details'.tr(),
                  style: const TextStyle(
                    color: AppTheme.accessibleCyan,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const Icon(
                  Icons.chevron_right_rounded,
                  color: AppTheme.accessibleCyan,
                  size: 16,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _showMeetDetailSheet(MeetData meet) {
    CyraModal.showBottomSheet<void>(
      context: context,
      semanticLabel: meet.name,
      accent: AppTheme.cyanAccent,
      child: StatefulBuilder(
        builder: (context, setModalState) {
          final now = DateTime.now();
          final hasAlert = _alerts.contains(meet.id);
          final dateStr = _dfFullMeetDate.format(meet.date);

          return SingleChildScrollView(
            padding: const EdgeInsets.only(bottom: 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    CyraBadge(
                      label: meet.tier.displayName.toUpperCase(),
                      accent: AppTheme.cyanAccent,
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  meet.name,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 24,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '${meet.venue} • ${meet.countryCode}',
                  style: TextStyle(
                    color: AppTheme.shellMuted,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  dateStr,
                  style: TextStyle(
                    color: AppTheme.shellMuted.withValues(alpha: 0.7),
                    fontSize: 12.5,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 18),

                // Weather Row
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.04),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.08),
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.wb_sunny_rounded,
                        color: AppTheme.goldAccent,
                        size: 20,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          meet.weather.tr(),
                          style: const TextStyle(
                            color: AppTheme.shellText,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),

                // Alert Toggle
                if (!meet.isCompleted(now)) ...[
                  SwitchListTile.adaptive(
                    activeThumbColor: AppTheme.cyanAccent,
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      'Send meet alerts'.tr(),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    subtitle: Text(
                      'Notify 1 hour before first discipline starts.'.tr(),
                      style: TextStyle(
                        color: AppTheme.shellMuted,
                        fontSize: 12,
                      ),
                    ),
                    value: hasAlert,
                    onChanged: (val) async {
                      HapticService.selection();
                      await _toggleMeetAlert(meet.id);
                      setModalState(() {});
                    },
                  ),
                  const Divider(color: Colors.white12, height: 28),
                ],

                // Schedule Title
                CyraSectionHeader(
                  title: 'EVENT SCHEDULE'.tr(),
                  subtitle: 'TIMETABLE',
                  accent: AppTheme.cyanAccent,
                ),
                const SizedBox(height: 10),

                // Schedule Grid
                ...meet.schedule.entries.map((item) {
                  final isMyDiscipline = item.key == widget.discipline;
                  return Container(
                    margin: const EdgeInsets.only(bottom: 6),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: isMyDiscipline
                          ? AppTheme.cyanAccent.withValues(alpha: 0.12)
                          : Colors.white.withValues(alpha: 0.03),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: isMyDiscipline
                            ? AppTheme.cyanAccent.withValues(alpha: 0.4)
                            : Colors.transparent,
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          isMyDiscipline
                              ? Icons.star_rounded
                              : Icons.directions_run_rounded,
                          color: isMyDiscipline
                              ? AppTheme.cyanAccent
                              : AppTheme.shellMuted,
                          size: 18,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            item.key.tr(),
                            style: TextStyle(
                              color: isMyDiscipline
                                  ? AppTheme.cyanAccent
                                  : Colors.white,
                              fontWeight: isMyDiscipline
                                  ? FontWeight.w900
                                  : FontWeight.bold,
                              fontSize: 13,
                            ),
                          ),
                        ),
                        Text(
                          item.value,
                          style: TextStyle(
                            color: isMyDiscipline
                                ? AppTheme.cyanAccent
                                : AppTheme.shellMuted,
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  );
                }),

                // Completed Results
                if (meet.results != null &&
                    meet.results!.containsKey(widget.discipline)) ...[
                  const Divider(color: Colors.white12, height: 28),
                  CyraSectionHeader(
                    title: 'TOP RESULTS: {discipline}'.trWith({
                      'discipline': widget.discipline,
                    }),
                    subtitle: 'STANDINGS',
                    accent: AppTheme.goldAccent,
                  ),
                  const SizedBox(height: 10),
                  ...meet.results![widget.discipline]!.map((res) {
                    Color medalColor = AppTheme.shellMuted;
                    if (res.rank == 1) medalColor = AppTheme.goldAccent;
                    if (res.rank == 2) medalColor = const Color(0xFFC0C7D3);
                    if (res.rank == 3) medalColor = const Color(0xFFD39163);

                    return Container(
                      margin: const EdgeInsets.only(bottom: 6),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.04),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: res.rank == 1
                              ? AppTheme.goldAccent.withValues(alpha: 0.25)
                              : Colors.transparent,
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 24,
                            height: 24,
                            decoration: BoxDecoration(
                              color: medalColor.withValues(alpha: 0.15),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: medalColor.withValues(alpha: 0.35),
                              ),
                            ),
                            child: Center(
                              child: Text(
                                '${res.rank}',
                                style: TextStyle(
                                  color: medalColor,
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              res.athleteName,
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                              ),
                            ),
                          ),
                          Text(
                            '${res.mark} (${res.countryCode})',
                            style: const TextStyle(
                              color: AppTheme.accessibleCyan,
                              fontWeight: FontWeight.w900,
                              fontSize: 13,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                ],
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _metric({
    required String title,
    required String value,
    required String detail,
    required Color accent,
  }) {
    return CyraCard(
      radius: 18,
      elevation: CyraElevation.e0,
      glow: accent.withValues(alpha: 0.08),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            value,
            style: const TextStyle(
              color: AppTheme.shellText,
              fontSize: 22,
              fontWeight: FontWeight.w900,
              fontFeatures: [FontFeature.tabularFigures()],
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            title,
            style: const TextStyle(
              color: AppTheme.shellText,
              fontWeight: FontWeight.w700,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            detail,
            style: TextStyle(
              color: AppTheme.shellMuted,
              height: 1.35,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  Widget _line({
    required IconData icon,
    required Color accent,
    required String text,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: accent.withValues(alpha: 0.16),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: accent.withValues(alpha: 0.3)),
          ),
          child: Icon(icon, color: accent, size: 16),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              text,
              style: TextStyle(
                color: AppTheme.shellMuted,
                height: 1.4,
                fontSize: 13.5,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
