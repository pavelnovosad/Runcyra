import 'dart:async';
import '../cyra/modal_semantics_scope.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import '../../models/social/athlete_connection_models.dart';
import '../../services/haptic_service.dart';
import '../../services/social/athlete_connection_service.dart';
import '../../screens/social/athlete_search_screen.dart';
import '../cyra/cyra_focusable_tap.dart';
import '../../localization/app_strings.dart';
import '../cyra/cyra_route_title.dart';
import '../../theme/app_theme.dart';

/// Modal sheet for managing friends and Live Training permissions (`can_view_live_training`).
class AthleteConnectionsSheet extends StatefulWidget {
  final String currentUserId;
  final int initialTabIndex; // 0 for Following, 1 for Followers

  const AthleteConnectionsSheet({
    super.key,
    required this.currentUserId,
    this.initialTabIndex = 0,
  });

  static Future<void> show({
    required BuildContext context,
    required String currentUserId,
    int initialTabIndex = 0,
  }) {
    HapticService.selection();
    return showCyraModalBottomSheet(
      context: context,
      semanticLabel: 'Athlete connections'.tr(context),
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => AthleteConnectionsSheet(
        currentUserId: currentUserId,
        initialTabIndex: initialTabIndex,
      ),
    );
  }

  @override
  State<AthleteConnectionsSheet> createState() =>
      _AthleteConnectionsSheetState();
}

class _AthleteConnectionsSheetState extends State<AthleteConnectionsSheet> {
  late int _selectedTab;
  final TextEditingController _filterController = TextEditingController();
  Timer? _filterDebounce;
  String _filter = '';
  int _serviceVersion = 0;
  int _cachedListVersion = -1;
  int _cachedListTab = -1;
  String _cachedListFilter = '';
  List<AthleteProfileSummary> _cachedFilteredList = const [];

  @override
  void initState() {
    super.initState();
    _selectedTab = widget.initialTabIndex;
    AthleteConnectionService.instance.addListener(_onConnectionsChanged);
  }

  void _onConnectionsChanged() {
    _serviceVersion++;
  }

  @override
  void dispose() {
    AthleteConnectionService.instance.removeListener(_onConnectionsChanged);
    _filterDebounce?.cancel();
    _filterController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
      child: Container(
        height: MediaQuery.of(context).size.height * 0.85,
        decoration: BoxDecoration(
          color: const Color(0xF20C0D10),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.08),
            width: 1,
          ),
        ),
        child: Column(
          children: [
            // 1. Grab handle
            const SizedBox(height: 12),
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(2),
              ),
            ),

            // 2. Segmented Navigation Bar: [ Sleduji | Sledující ]
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 10),
              child: Row(
                children: [
                  Expanded(
                    child: Container(
                      height: 38,
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.06),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Semantics(
                        role: SemanticsRole.tabBar,
                        container: true,
                        explicitChildNodes: true,
                        child: Row(
                          children: [
                            _buildTabItem(0, 'Following'.tr(context)),
                            _buildTabItem(1, 'Followers'.tr(context)),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  // Add Friend button
                  CyraFocusableTap(
                    semanticLabel: 'Add friend'.tr(context),
                    onTap: () {
                      HapticService.selection();
                      Navigator.of(context).push(
                        cyraPageRoute(
                          routeName: '/athlete_search_screen',
                          title: 'Athlete Search',
                          builder: (_) => AthleteSearchScreen(
                            currentUserId: widget.currentUserId,
                          ),
                        ),
                      );
                    },
                    child: Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: const Color(0xFFFF5A36).withValues(alpha: 0.15),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: const Color(
                            0xFFFF5A36,
                          ).withValues(alpha: 0.35),
                          width: 1,
                        ),
                      ),
                      child: const Icon(
                        Icons.person_add_rounded,
                        size: 18,
                        color: Color(0xFFFF5A36),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // 3. Filter Search Bar
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
              child: Container(
                constraints: const BoxConstraints(minHeight: 44),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.05),
                  borderRadius: BorderRadius.circular(12),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 12),
                alignment: Alignment.center,
                child: TextField(
                  controller: _filterController,
                  onChanged: (val) {
                    final normalized = val.trim().toLowerCase();
                    _filterDebounce?.cancel();
                    if (normalized.isEmpty) {
                      if (_filter.isNotEmpty) {
                        setState(() => _filter = '');
                      }
                      return;
                    }
                    _filterDebounce = Timer(
                      const Duration(milliseconds: 180),
                      () {
                        if (!mounted || normalized == _filter) return;
                        setState(() => _filter = normalized);
                      },
                    );
                  },
                  style: const TextStyle(color: Colors.white, fontSize: 13.5),
                  decoration: InputDecoration(
                    labelText: 'Filter friends'.tr(context),
                    labelStyle: TextStyle(
                      color: Colors.white.withValues(alpha: 0.7),
                      fontSize: 11.5,
                    ),
                    hintText: 'Filter friends...'.tr(context),
                    hintStyle: TextStyle(
                      color: AppTheme.textMuted,
                      fontSize: 13,
                    ),
                    isDense: true,
                    border: InputBorder.none,
                    icon: Icon(
                      Icons.search_rounded,
                      size: 16,
                      color: Colors.white.withValues(alpha: 0.4),
                    ),
                  ),
                ),
              ),
            ),

            const Divider(color: Colors.white10, height: 16),

            // 4. Athletes List with Live Permission Switch
            Expanded(
              child: ListenableBuilder(
                listenable: AthleteConnectionService.instance,
                builder: (context, _) {
                  final List<AthleteProfileSummary> list;
                  if (_cachedListVersion == _serviceVersion &&
                      _cachedListTab == _selectedTab &&
                      _cachedListFilter == _filter) {
                    list = _cachedFilteredList;
                  } else {
                    final fullList = _selectedTab == 0
                        ? AthleteConnectionService.instance.getFollowing(
                            widget.currentUserId,
                          )
                        : AthleteConnectionService.instance.getFollowers(
                            widget.currentUserId,
                          );

                    list = fullList.where((athlete) {
                      if (_filter.isEmpty) return true;
                      return athlete.name.toLowerCase().contains(_filter) ||
                          athlete.handle.toLowerCase().contains(_filter) ||
                          (athlete.club?.toLowerCase().contains(_filter) ??
                              false);
                    }).toList();
                    _cachedListVersion = _serviceVersion;
                    _cachedListTab = _selectedTab;
                    _cachedListFilter = _filter;
                    _cachedFilteredList = list;
                  }

                  if (list.isEmpty) {
                    return Center(
                      child: Semantics(
                        liveRegion: true,
                        container: true,
                        child: Text(
                          _filter.isNotEmpty
                              ? 'No results found'.tr(context)
                              : (_selectedTab == 0
                                        ? 'You are not following anyone yet.'
                                        : 'You have no followers yet.')
                                    .tr(context),
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.5),
                            fontSize: 14,
                          ),
                        ),
                      ),
                    );
                  }

                  return Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 4, 20, 4),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: Semantics(
                            liveRegion: true,
                            container: true,
                            child: Text(
                              '${list.length}',
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.6),
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ),
                      Expanded(
                        child: ListView.separated(
                          padding: const EdgeInsets.fromLTRB(20, 6, 20, 30),
                          physics: const BouncingScrollPhysics(),
                          itemCount: list.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 10),
                          itemBuilder: (context, index) {
                            final athlete = list[index];
                            return _FriendTile(
                              athlete: athlete,
                              currentUserId: widget.currentUserId,
                              isFollowerTab: _selectedTab == 1,
                            );
                          },
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTabItem(int index, String title) {
    final selected = _selectedTab == index;
    return Expanded(
      child: CyraFocusableTap(
        selected: selected,
        inMutuallyExclusiveGroup: true,
        semanticRole: SemanticsRole.tab,
        onTap: () {
          HapticService.selection();
          setState(() => _selectedTab = index);
        },
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          decoration: BoxDecoration(
            color: selected ? const Color(0xFF2C3240) : Colors.transparent,
            borderRadius: BorderRadius.circular(9),
          ),
          alignment: Alignment.center,
          child: Text(
            title,
            style: TextStyle(
              color: selected ? Colors.white : Colors.white54,
              fontSize: 12.5,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }
}

class _FriendTile extends StatelessWidget {
  final AthleteProfileSummary athlete;
  final String currentUserId;
  final bool isFollowerTab;

  const _FriendTile({
    required this.athlete,
    required this.currentUserId,
    this.isFollowerTab = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xE6141720),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.07),
          width: 0.8,
        ),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 20,
            backgroundColor: const Color(0xFF242A38),
            child: Text(
              _getInitials(athlete.name),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  athlete.name,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.2,
                  ),
                ),
                Text(
                  athlete.club ?? athlete.handle,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.5),
                    fontSize: 11.5,
                  ),
                ),
              ],
            ),
          ),
          // Permission Switch for Live Training
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Live tracking'.tr(context),
                style: TextStyle(
                  color: athlete.canViewLiveTraining
                      ? const Color(0xFFFF5A36)
                      : AppTheme.textMuted,
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  letterSpacing: -0.1,
                ),
              ),
              const SizedBox(height: 2),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Transform.scale(
                    scale: 0.7,
                    child: Semantics(
                      label: 'Live tracking: {name}'
                          .tr(context)
                          .replaceAll('{name}', athlete.name),
                      child: CupertinoSwitch(
                        value: athlete.canViewLiveTraining,
                        activeTrackColor: const Color(0xFFFF5A36),
                        onChanged: (value) {
                          final targetKey =
                              athlete.connectionId ?? athlete.userId;
                          AthleteConnectionService.instance
                              .updateLivePermission(targetKey, value);
                        },
                      ),
                    ),
                  ),
                  PopupMenuButton<String>(
                    tooltip: 'Connection options'.tr(context),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 36,
                      minHeight: 36,
                    ),
                    icon: Icon(
                      Icons.more_vert_rounded,
                      size: 18,
                      color: Colors.white.withValues(alpha: 0.4),
                    ),
                    color: const Color(0xFF1E232E),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    onSelected: (action) async {
                      if (action == 'unfollow') {
                        final confirmed = await showDialog<bool>(
                          context: context,
                          builder: (dlgCtx) => AlertDialog(
                            scrollable: true,
                            title: Text('Unfollow?'.tr(dlgCtx)),
                            content: Text(
                              'Are you sure you want to unfollow {name}?'
                                  .tr(dlgCtx)
                                  .replaceAll('{name}', athlete.name),
                            ),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(dlgCtx, false),
                                child: Text('Cancel'.tr()),
                              ),
                              TextButton(
                                onPressed: () => Navigator.pop(dlgCtx, true),
                                style: TextButton.styleFrom(
                                  foregroundColor: const Color(0xFFB91C1C),
                                ),
                                child: Text('Unfollow'.tr(dlgCtx)),
                              ),
                            ],
                          ),
                        );
                        if (confirmed != true) return;
                        await AthleteConnectionService.instance.unfollowAthlete(
                          currentUserId,
                          athlete.userId,
                        );
                      } else if (action == 'remove_follower') {
                        final confirmed = await showDialog<bool>(
                          context: context,
                          builder: (dialogCtx) => AlertDialog(
                            scrollable: true,
                            title: Semantics(
                              header: true,
                              headingLevel: 2,
                              child: Text('Remove follower?'.tr(dialogCtx)),
                            ),
                            content: Text(athlete.name),
                            actions: [
                              TextButton(
                                onPressed: () =>
                                    Navigator.of(dialogCtx).pop(false),
                                child: Text('Cancel'.tr(dialogCtx)),
                              ),
                              TextButton(
                                onPressed: () =>
                                    Navigator.of(dialogCtx).pop(true),
                                style: TextButton.styleFrom(
                                  foregroundColor: const Color(0xFFFF3B30),
                                ),
                                child: Text('Remove'.tr(dialogCtx)),
                              ),
                            ],
                          ),
                        );
                        if (confirmed != true) return;
                        await AthleteConnectionService.instance.removeFollower(
                          currentUserId,
                          athlete.userId,
                        );
                      }
                    },
                    itemBuilder: (context) => [
                      if (!isFollowerTab)
                        PopupMenuItem(
                          value: 'unfollow',
                          child: Row(
                            children: [
                              const Icon(
                                Icons.person_remove_rounded,
                                size: 16,
                                color: Colors.white70,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                'Unfollow'.tr(context),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        )
                      else
                        PopupMenuItem(
                          value: 'remove_follower',
                          child: Row(
                            children: [
                              const Icon(
                                Icons.person_remove_rounded,
                                size: 16,
                                color: Colors.white70,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                'Remove follower'.tr(context),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  static String _getInitials(String name) {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty) return 'A';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
  }
}
