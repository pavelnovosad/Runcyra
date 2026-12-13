class SocialRivalSnapshot {
  const SocialRivalSnapshot({
    required this.displayName,
    required this.focusEvent,
    required this.rankLabel,
    required this.overallGap,
    required this.xpGap,
    required this.tensionLabel,
    required this.summary,
  });

  final String displayName;
  final String focusEvent;
  final String rankLabel;
  final int overallGap;
  final int xpGap;
  final String tensionLabel;
  final String summary;
}

class ClubStandingSnapshot {
  const ClubStandingSnapshot({
    required this.clubName,
    required this.seasonLabel,
    required this.position,
    required this.members,
    required this.score,
    required this.gapToNext,
    required this.summary,
  });

  final String clubName;
  final String seasonLabel;
  final int position;
  final int members;
  final int score;
  final int gapToNext;
  final String summary;
}

class WeeklyBattleSnapshot {
  const WeeklyBattleSnapshot({
    required this.title,
    required this.progressLabel,
    required this.progress,
    required this.targetLabel,
    required this.summary,
  });

  final String title;
  final String progressLabel;
  final double progress;
  final String targetLabel;
  final String summary;
}

class SharedMissionSnapshot {
  const SharedMissionSnapshot({
    required this.title,
    required this.windowLabel,
    required this.membersJoined,
    required this.progressLabel,
    required this.summary,
  });

  final String title;
  final String windowLabel;
  final int membersJoined;
  final String progressLabel;
  final String summary;
}

class CommunityProofItem {
  const CommunityProofItem({
    required this.headline,
    required this.detail,
    required this.badge,
  });

  final String headline;
  final String detail;
  final String badge;
}

class CreatorExportSnapshot {
  const CreatorExportSnapshot({
    required this.headline,
    required this.primaryMetric,
    required this.secondaryMetric,
    required this.shareFormat,
    required this.summary,
  });

  final String headline;
  final String primaryMetric;
  final String secondaryMetric;
  final String shareFormat;
  final String summary;
}

class ClubMemberPulse {
  const ClubMemberPulse({
    required this.name,
    required this.role,
    required this.momentumLabel,
    required this.contributionLabel,
    required this.isUser,
  });

  final String name;
  final String role;
  final String momentumLabel;
  final String contributionLabel;
  final bool isUser;
}

class TeamChallengePulse {
  const TeamChallengePulse({
    required this.title,
    required this.progress,
    required this.progressLabel,
    required this.rewardLabel,
    required this.summary,
  });

  final String title;
  final double progress;
  final String progressLabel;
  final String rewardLabel;
  final String summary;
}

class CommunityFeedEntry {
  const CommunityFeedEntry({
    required this.headline,
    required this.detail,
    required this.contextLabel,
    required this.highlighted,
  });

  final String headline;
  final String detail;
  final String contextLabel;
  final bool highlighted;
}

class SocialEngagementSnapshot {
  const SocialEngagementSnapshot({
    required this.rival,
    required this.club,
    required this.weeklyBattle,
    required this.sharedMission,
    required this.communityProof,
    required this.creatorExport,
    required this.clubRoster,
    required this.teamChallenges,
    required this.communityFeed,
  });

  final SocialRivalSnapshot? rival;
  final ClubStandingSnapshot club;
  final WeeklyBattleSnapshot weeklyBattle;
  final SharedMissionSnapshot sharedMission;
  final List<CommunityProofItem> communityProof;
  final CreatorExportSnapshot creatorExport;
  final List<ClubMemberPulse> clubRoster;
  final List<TeamChallengePulse> teamChallenges;
  final List<CommunityFeedEntry> communityFeed;
}
