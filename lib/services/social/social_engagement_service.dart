import 'dart:math' as math;

import '../../models/athlete_identity_profile.dart';
import '../../models/challenge_hub_models.dart';
import '../../models/game_leaderboard.dart';
import '../../models/game_mode_athlete.dart';
import '../../models/social_engagement_models.dart';
import '../../models/training_session.dart';
import '../../models/user_profile.dart';

class SocialEngagementService {
  const SocialEngagementService();

  SocialEngagementSnapshot build({
    required AthleteIdentityProfile identity,
    required UserProfile profile,
    required GameModeAthlete athlete,
    required GameLeaderboardSnapshot leaderboard,
    required List<TrainingSession> sessions,
    required ChallengeHubSnapshot challenges,
    required int streakDays,
  }) {
    final currentUser = leaderboard.currentUser;
    final rival = _selectPrimaryRival(currentUser, leaderboard);
    final weekSessions = sessions
        .where(
          (session) => !session.dateTime.isBefore(
            DateTime.now().subtract(const Duration(days: 6)),
          ),
        )
        .toList();
    final weekDistance = weekSessions.fold<double>(
      0,
      (sum, session) => sum + session.distance,
    );
    final weekScore =
        (weekSessions.length * 14) +
        weekDistance.round() +
        (athlete.prestige ~/ 4) +
        math.max(0, streakDays * 2);
    final targetScore = math.max(80, identity.cadenceSessionsPerWeek * 28);
    final seasonKey = _seasonKey();
    final clubName = _clubName(identity, profile);
    final clubPosition = (1 + ((100 - math.min(99, weekScore)) ~/ 20)).toInt();
    final gapToNext = math.max(0, targetScore - weekScore).toInt();

    final weeklyBattle = WeeklyBattleSnapshot(
      title: identity.socialMode == 'Team battle'
          ? '$clubName weekly battle'
          : '${identity.athleteType} weekly battle',
      progressLabel: '$weekScore / $targetScore',
      progress: (weekScore / targetScore).clamp(0, 1).toDouble(),
      targetLabel: gapToNext == 0
          ? 'Target cleared'
          : '$gapToNext pts to next tier',
      summary: identity.socialMode == 'Team battle'
          ? 'Every session, XP push, and challenge close now contributes to the club table instead of floating as isolated progress.'
          : 'The weekly battle gives the app a repeatable social pressure even when you mostly train solo.',
    );

    final sharedMission = SharedMissionSnapshot(
      title: _sharedMissionTitle(identity),
      windowLabel: '7-day mission',
      membersJoined: 8 + (challenges.momentumScore ~/ 5),
      progressLabel:
          '${weekSessions.length}/${identity.cadenceSessionsPerWeek} key sessions',
      summary:
          'Shared missions work because they frame consistency, recovery, and discipline as something the user can win with others, not alone in a hidden log.',
    );

    final communityProof = _communityProof(
      identity: identity,
      athlete: athlete,
      sessions: sessions,
      challenges: challenges,
      streakDays: streakDays,
    );

    final creatorExport = _creatorExport(
      identity: identity,
      athlete: athlete,
      sessions: sessions,
      streakDays: streakDays,
      communityProof: communityProof,
    );
    final clubRoster = _clubRoster(
      identity: identity,
      profile: profile,
      athlete: athlete,
      streakDays: streakDays,
      weekSessions: weekSessions,
    );
    final teamChallenges = _teamChallenges(
      identity: identity,
      weekSessions: weekSessions,
      weekDistance: weekDistance,
      challenges: challenges,
      streakDays: streakDays,
    );
    final communityFeed = _communityFeed(
      identity: identity,
      athlete: athlete,
      sessions: sessions,
      challenges: challenges,
      streakDays: streakDays,
      rival: rival,
      clubName: clubName,
    );

    return SocialEngagementSnapshot(
      rival: rival == null
          ? null
          : SocialRivalSnapshot(
              displayName: rival.displayName,
              focusEvent: rival.focusEvent,
              rankLabel: rival.rank == null ? 'Nearby rival' : '#${rival.rank}',
              overallGap: math.max(0, rival.overall - currentUser.overall),
              xpGap: math.max(0, rival.xp - currentUser.xp),
              tensionLabel: _rivalTensionLabel(rival, currentUser),
              summary:
                  '${rival.displayName} is the cleanest pressure point because they are close enough to matter and visible enough to create tomorrow tension.',
            ),
      club: ClubStandingSnapshot(
        clubName: clubName,
        seasonLabel: seasonKey,
        position: clubPosition,
        members: 18 + identity.cadenceSessionsPerWeek,
        score: weekScore.toInt(),
        gapToNext: gapToNext,
        summary: clubPosition <= 2
            ? '$clubName is already in a promotion lane. Hold the rhythm.'
            : '$clubName still has a catchable gap before the next club tier.',
      ),
      weeklyBattle: weeklyBattle,
      sharedMission: sharedMission,
      communityProof: communityProof,
      creatorExport: creatorExport,
      clubRoster: clubRoster,
      teamChallenges: teamChallenges,
      communityFeed: communityFeed,
    );
  }

  GameLeaderboardEntry? _selectPrimaryRival(
    GameLeaderboardEntry currentUser,
    GameLeaderboardSnapshot snapshot,
  ) {
    final candidates = <GameLeaderboardEntry>[
      ...snapshot.visibleEntries,
      ...snapshot.top200,
      ...snapshot.aroundUser,
    ].where((entry) => entry.userId != currentUser.userId).toList();
    if (candidates.isEmpty) {
      return null;
    }

    final currentRank = currentUser.rank;
    if (currentRank != null) {
      final ahead = candidates.where((entry) {
        final rank = entry.rank;
        return rank != null && rank < currentRank;
      }).toList();
      if (ahead.isNotEmpty) {
        ahead.sort(
          (a, b) => (currentRank - a.rank!).compareTo(currentRank - b.rank!),
        );
        return ahead.first;
      }
    }

    candidates.sort((a, b) {
      final aGap = (a.overall - currentUser.overall).abs();
      final bGap = (b.overall - currentUser.overall).abs();
      return aGap.compareTo(bGap);
    });
    return candidates.first;
  }

  String _seasonKey() {
    final now = DateTime.now();
    final seasonIndex = (((now.month - 1) ~/ 1) % 12) + 1;
    return 'Season ${now.year}.$seasonIndex';
  }

  String _clubName(AthleteIdentityProfile identity, UserProfile profile) {
    final base = profile.name.trim().isEmpty ? 'Runcyra' : profile.name.trim();
    switch (identity.primaryFocus) {
      case 'Athletics':
        return '$base Track Club';
      case 'Recovery first':
        return '$base Reset Crew';
      case 'Hybrid training':
        return '$base Performance Unit';
      default:
        return '$base Tempo Club';
    }
  }

  String _sharedMissionTitle(AthleteIdentityProfile identity) {
    switch (identity.primaryGoal) {
      case 'Prepare for racing':
        return 'Race runway mission';
      case 'Chase performance':
        return 'Breakthrough PB mission';
      case 'Return after a break':
        return 'Comeback consistency mission';
      default:
        return 'Consistency build mission';
    }
  }

  List<CommunityProofItem> _communityProof({
    required AthleteIdentityProfile identity,
    required GameModeAthlete athlete,
    required List<TrainingSession> sessions,
    required ChallengeHubSnapshot challenges,
    required int streakDays,
  }) {
    final items = <CommunityProofItem>[];
    final latest = sessions.isEmpty
        ? null
        : (sessions.toList()..sort((a, b) => b.dateTime.compareTo(a.dateTime)))
              .first;
    if (latest != null) {
      items.add(
        CommunityProofItem(
          headline:
              '${latest.activityType.displayName} ${latest.distance.toStringAsFixed(latest.distance >= 10 ? 0 : 1)} km',
          detail:
              'Post-race storytelling works better when the feed says what the effort means for ${identity.seasonTarget.toLowerCase()}.',
          badge: latest.isRace ? 'Race proof' : 'Training proof',
        ),
      );
    }
    items.add(
      CommunityProofItem(
        headline:
            '$streakDays-day ${identity.primaryGoal.toLowerCase()} streak',
        detail:
            'This is not only a count. It is evidence that the user is still protecting the behavior identity they chose in onboarding.',
        badge: 'Streak meaning',
      ),
    );
    items.add(
      CommunityProofItem(
        headline:
            '${challenges.momentumScore}/100 momentum with ${athlete.fans} fans',
        detail:
            'Community proof gets stronger when the game layer and the real training layer tell the same story.',
        badge: 'Momentum proof',
      ),
    );
    return items;
  }

  CreatorExportSnapshot _creatorExport({
    required AthleteIdentityProfile identity,
    required GameModeAthlete athlete,
    required List<TrainingSession> sessions,
    required int streakDays,
    required List<CommunityProofItem> communityProof,
  }) {
    final latest = sessions.isEmpty
        ? null
        : (sessions.toList()..sort((a, b) => b.dateTime.compareTo(a.dateTime)))
              .first;
    if (latest != null && latest.isRace) {
      return CreatorExportSnapshot(
        headline: 'Post-race story',
        primaryMetric:
            '${latest.activityType.displayName} ${latest.distance.toStringAsFixed(latest.distance >= 10 ? 0 : 1)} km',
        secondaryMetric: identity.seasonTarget,
        shareFormat: 'IG Story',
        summary:
            'Use a race-first story card when the effort changes the season narrative, not only the stats table.',
      );
    }
    if (latest != null && latest.distance >= 15) {
      return CreatorExportSnapshot(
        headline: 'Long run proof',
        primaryMetric:
            '${latest.distance.toStringAsFixed(latest.distance >= 10 ? 0 : 1)} km',
        secondaryMetric: '$streakDays-day discipline streak',
        shareFormat: 'TikTok vertical',
        summary: 'Long-run cards should frame durability, not only mileage.',
      );
    }
    return CreatorExportSnapshot(
      headline: communityProof.first.headline,
      primaryMetric: '${athlete.focusEvent} | ${athlete.overall} OVR',
      secondaryMetric: '$streakDays-day streak',
      shareFormat: 'IG Portrait',
      summary:
          'Creator exports should promote the strongest proof-of-progress card available right now.',
    );
  }

  List<ClubMemberPulse> _clubRoster({
    required AthleteIdentityProfile identity,
    required UserProfile profile,
    required GameModeAthlete athlete,
    required int streakDays,
    required List<TrainingSession> weekSessions,
  }) {
    final weekDistance = weekSessions.fold<double>(
      0,
      (sum, session) => sum + session.distance,
    );
    final baseName = profile.name.trim().isEmpty
        ? 'Athlete'
        : profile.name.trim();
    return <ClubMemberPulse>[
      ClubMemberPulse(
        name: '$baseName (You)',
        role: identity.athleteType,
        momentumLabel: '$streakDays-day streak',
        contributionLabel:
            '${weekSessions.length} session${weekSessions.length == 1 ? '' : 's'} • ${weekDistance.toStringAsFixed(weekDistance >= 100 ? 0 : 1)} km',
        isUser: true,
      ),
      ClubMemberPulse(
        name: 'Nova Blaze',
        role: 'Rival captain',
        momentumLabel: '${athlete.focusEvent} pressure',
        contributionLabel: '${athlete.prestige} prestige carry',
        isUser: false,
      ),
      ClubMemberPulse(
        name: 'Mara Vale',
        role: 'Recovery anchor',
        momentumLabel: 'Sleep and reset lane',
        contributionLabel:
            '${math.max(2, athlete.recoveryLabLevel + 2)} recovery wins this week',
        isUser: false,
      ),
      ClubMemberPulse(
        name: 'Orion Pace',
        role: 'Mission closer',
        momentumLabel: '${identity.primaryGoal} push',
        contributionLabel:
            '${math.max(3, athlete.trainingSessions ~/ 3)} key-session closures',
        isUser: false,
      ),
    ];
  }

  List<TeamChallengePulse> _teamChallenges({
    required AthleteIdentityProfile identity,
    required List<TrainingSession> weekSessions,
    required double weekDistance,
    required ChallengeHubSnapshot challenges,
    required int streakDays,
  }) {
    final cadenceTarget = math.max(3, identity.cadenceSessionsPerWeek);
    final distanceTarget = math.max(24, identity.cadenceSessionsPerWeek * 8);
    return <TeamChallengePulse>[
      TeamChallengePulse(
        title: 'Club cadence week',
        progress: (weekSessions.length / cadenceTarget).clamp(0, 1).toDouble(),
        progressLabel: '${weekSessions.length}/$cadenceTarget sessions',
        rewardLabel: '+12 club pts',
        summary:
            'Make the team board feel real by closing the weekly cadence together instead of treating training as isolated logs.',
      ),
      TeamChallengePulse(
        title: 'Shared runway distance',
        progress: (weekDistance / distanceTarget).clamp(0, 1).toDouble(),
        progressLabel:
            '${weekDistance.toStringAsFixed(weekDistance >= 100 ? 0 : 1)}/$distanceTarget km',
        rewardLabel: '+8 battle pts',
        summary:
            'Distance works here as a team pressure mechanic only when it supports the same season arc the club is chasing.',
      ),
      TeamChallengePulse(
        title: 'Momentum closeout',
        progress: (challenges.momentumScore / 100).clamp(0, 1).toDouble(),
        progressLabel: '${challenges.momentumScore}/100 momentum',
        rewardLabel: '$streakDays-day streak carry',
        summary:
            'Mission tension stays alive when streak and challenge momentum can visibly move the club table.',
      ),
    ];
  }

  List<CommunityFeedEntry> _communityFeed({
    required AthleteIdentityProfile identity,
    required GameModeAthlete athlete,
    required List<TrainingSession> sessions,
    required ChallengeHubSnapshot challenges,
    required int streakDays,
    required GameLeaderboardEntry? rival,
    required String clubName,
  }) {
    final sorted = [...sessions]
      ..sort((a, b) => b.dateTime.compareTo(a.dateTime));
    final latest = sorted.isEmpty ? null : sorted.first;
    final feed = <CommunityFeedEntry>[];
    if (latest != null) {
      feed.add(
        CommunityFeedEntry(
          headline:
              '${latest.activityType.displayName} ${latest.distance.toStringAsFixed(latest.distance >= 10 ? 0 : 1)} km logged',
          detail:
              'This matters because it pushes ${identity.seasonTarget.toLowerCase()} forward and gives $clubName a real contribution line, not just another activity row.',
          contextLabel: latest.isRace ? 'Race proof' : 'Training proof',
          highlighted: latest.isRace,
        ),
      );
    }
    feed.add(
      CommunityFeedEntry(
        headline: '$streakDays-day streak is still alive',
        detail:
            'That streak is now social proof of discipline for the club board, not just a private count hidden in profile.',
        contextLabel: 'Streak meaning',
        highlighted: streakDays >= 7,
      ),
    );
    feed.add(
      CommunityFeedEntry(
        headline: '${challenges.momentumScore}/100 mission momentum',
        detail:
            'Challenge progress turns into visible club pressure when the team can see who is carrying the weekly mission load.',
        contextLabel: 'Mission proof',
        highlighted: challenges.momentumScore >= 72,
      ),
    );
    if (rival != null) {
      feed.add(
        CommunityFeedEntry(
          headline: '${rival.displayName} still ahead in ${rival.focusEvent}',
          detail:
              'A real rival keeps the feed sharp because it gives tomorrow a visible target instead of generic motivation.',
          contextLabel: 'Rival pressure',
          highlighted: true,
        ),
      );
    }
    return feed;
  }

  String _rivalTensionLabel(
    GameLeaderboardEntry rival,
    GameLeaderboardEntry currentUser,
  ) {
    final overallGap = rival.overall - currentUser.overall;
    if (overallGap <= 2) {
      return 'Photo finish';
    }
    if (overallGap <= 8) {
      return 'Catchable';
    }
    return 'Build pressure';
  }
}
