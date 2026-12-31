import 'package:flutter/material.dart';
import 'command_metric.dart';

class CommunityInboxItem {
  const CommunityInboxItem({
    required this.title,
    required this.body,
    required this.priorityLabel,
    required this.accent,
  });

  final String title;
  final String body;
  final String priorityLabel;
  final Color accent;
}

class CommunityFeedEntry {
  const CommunityFeedEntry({
    required this.title,
    required this.body,
    required this.tag,
    required this.accent,
  });

  final String title;
  final String body;
  final String tag;
  final Color accent;
}

class CommunitySquadCard {
  const CommunitySquadCard({
    required this.title,
    required this.summary,
    required this.energyLabel,
    required this.accent,
  });

  final String title;
  final String summary;
  final String energyLabel;
  final Color accent;
}

typedef CommunityCommandMetric = CommandMetric;

class CommunityCommandSnapshot {
  const CommunityCommandSnapshot({
    required this.commandScore,
    required this.commandLabel,
    required this.commandSummary,
    required this.metrics,
    required this.inbox,
    required this.feed,
    required this.squads,
  });

  final int commandScore;
  final String commandLabel;
  final String commandSummary;
  final List<CommunityCommandMetric> metrics;
  final List<CommunityInboxItem> inbox;
  final List<CommunityFeedEntry> feed;
  final List<CommunitySquadCard> squads;
}
