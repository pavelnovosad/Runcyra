import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../localization/app_strings.dart';
import '../../models/top_list_entry.dart';
import '../../services/haptic_service.dart';
import '../cyra/cyra.dart';

/// Sub-widget representing a Podium Hero card in the Athletics Leaderboard.
class AthleticsLeaderboardPodiumCard extends StatelessWidget {
  const AthleticsLeaderboardPodiumCard({
    super.key,
    required this.entry,
    required this.isFollowed,
    required this.onTap,
    this.width = 220,
  });

  final TopListEntry entry;
  final bool isFollowed;
  final VoidCallback onTap;
  final double? width;

  @override
  Widget build(BuildContext context) {
    final Color rankColor = entry.rank == 1
        ? AppTheme.goldAccent
        : entry.rank == 2
        ? const Color(0xFFE2E8F0)
        : entry.rank == 3
        ? const Color(0xFFCD7F32)
        : AppTheme.cyanAccent;

    return SizedBox(
      width: width,
      child: CyraCard(
        elevation: entry.rank == 1 ? CyraElevation.e2 : CyraElevation.e1,
        glow: entry.rank == 1 ? rankColor.withValues(alpha: 0.18) : null,
        onTap: onTap,
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: width == null ? MainAxisSize.min : MainAxisSize.max,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                CyraBadge(
                  label: '#${entry.rank}',
                  accent: rankColor,
                  variant: entry.rank == 1
                      ? CyraBadgeVariant.glow
                      : CyraBadgeVariant.solid,
                ),
                const Spacer(),
                Text(
                  entry.mark,
                  style: AppType.metricSmall(color: rankColor).copyWith(
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              entry.athleteName,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppTheme.shellText,
                fontSize: 17,
                fontWeight: FontWeight.w800,
                height: 1.15,
              ),
            ),
            if (width == null) const SizedBox(height: 12) else const Spacer(),
            Row(
              children: [
                Text(
                  entry.countryCode,
                  style: TextStyle(
                    color: AppTheme.shellText.withValues(alpha: 0.8),
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
                const Spacer(),
                Icon(
                  isFollowed
                      ? Icons.favorite_rounded
                      : Icons.favorite_border_rounded,
                  color: isFollowed ? AppTheme.danger : AppTheme.shellMuted,
                  size: 16,
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              '${entry.venue} • ${DateFormat('d MMM').format(entry.date)}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppTheme.shellMuted,
                fontSize: 11.5,
                height: 1.3,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Sub-widget representing a row item in the Athletics Leaderboard list.
class AthleticsLeaderboardEntryCard extends StatelessWidget {
  const AthleticsLeaderboardEntryCard({
    super.key,
    required this.entry,
    required this.isFollowed,
    required this.isFantasyPicked,
    required this.onOpenAthlete,
    required this.onToggleFollow,
    required this.onToggleFantasy,
  });

  final TopListEntry entry;
  final bool isFollowed;
  final bool isFantasyPicked;
  final VoidCallback onOpenAthlete;
  final VoidCallback onToggleFollow;
  final VoidCallback onToggleFantasy;

  @override
  Widget build(BuildContext context) {
    return CyraCard(
      elevation: CyraElevation.e1,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: <Widget>[
          Expanded(
            child: CyraFocusableTap(
              onTap: onOpenAthlete,
              borderRadius: BorderRadius.circular(12),
              child: Row(
                children: <Widget>[
                  Container(
                    width: 36,
                    height: 36,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppTheme.shellSurfaceAlt,
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.12),
                        width: 1.0,
                      ),
                    ),
                    child: Text(
                      '${entry.rank}',
                      style: const TextStyle(
                        color: AppTheme.shellText,
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          entry.athleteName,
                          style: const TextStyle(
                            color: AppTheme.shellText,
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '${entry.countryCode} • ${entry.venue}',
                          style: const TextStyle(
                            color: AppTheme.shellMuted,
                            fontSize: 12.5,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${entry.mark} • ${DateFormat('d MMM').format(entry.date)}',
                          style:
                              AppType.metricSmall(
                                color: AppTheme.accessibleCyan,
                              ).copyWith(
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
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
          const SizedBox(width: 12),
          Column(
            children: <Widget>[
              _LeaderboardIconAction(
                onTap: onToggleFantasy,
                icon: isFantasyPicked
                    ? Icons.emoji_events_rounded
                    : Icons.emoji_events_outlined,
                label: 'Fantasy pick'.tr(),
                toggled: isFantasyPicked,
                color: AppTheme.goldAccent,
              ),
              const SizedBox(height: 8),
              _LeaderboardIconAction(
                onTap: onToggleFollow,
                icon: isFollowed
                    ? Icons.favorite_rounded
                    : Icons.favorite_border_rounded,
                label: 'Favourite'.tr(),
                toggled: isFollowed,
                color: AppTheme.danger,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _LeaderboardIconAction extends StatelessWidget {
  const _LeaderboardIconAction({
    required this.onTap,
    required this.icon,
    required this.label,
    required this.toggled,
    required this.color,
  });

  final VoidCallback onTap;
  final IconData icon;

  // Both actions render the same circle with a different icon, so the name a
  // screen reader announces has to come from the caller.
  final String label;
  final bool toggled;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      button: true,
      toggled: toggled,
      label: label,
      child: InkWell(
        onTap: () {
          HapticService.selection();
          onTap();
        },
        borderRadius: BorderRadius.circular(999),
        child: Ink(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: color.withValues(alpha: 0.14),
          ),
          child: Icon(icon, color: color, size: 18),
        ),
      ),
    );
  }
}
