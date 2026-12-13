import 'package:flutter/material.dart';

enum ShellWorkspaceLaneType {
  nutrition,
  game,
  athletics,
  profile,
  commandDeck,
  feed,
}

class ShellWorkspaceLaneSnapshot {
  const ShellWorkspaceLaneSnapshot({
    required this.type,
    required this.title,
    required this.badge,
    required this.detail,
    required this.actionLabel,
    required this.accent,
  });

  final ShellWorkspaceLaneType type;
  final String title;
  final String badge;
  final String detail;
  final String actionLabel;
  final Color accent;
}

class ShellWorkspaceActionSnapshot {
  const ShellWorkspaceActionSnapshot({
    required this.type,
    required this.label,
    required this.detail,
    required this.accent,
  });

  final ShellWorkspaceLaneType type;
  final String label;
  final String detail;
  final Color accent;
}

class ShellWorkspaceSnapshot {
  const ShellWorkspaceSnapshot({
    required this.headline,
    required this.summary,
    required this.bestNextMove,
    required this.lanes,
  });

  final String headline;
  final String summary;
  final ShellWorkspaceActionSnapshot bestNextMove;
  final List<ShellWorkspaceLaneSnapshot> lanes;
}
