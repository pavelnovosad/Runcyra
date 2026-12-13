import 'package:flutter/material.dart';

enum ShareableAthleteCardType {
  postRaceStory,
  longRunProof,
  streakMeaning,
  challengeWin,
  communityProof,
  photoFinish,
  equipmentStats,
}

class ShareableAthleteCard {
  const ShareableAthleteCard({
    required this.type,
    required this.title,
    required this.headline,
    required this.primaryMetric,
    required this.secondaryMetric,
    required this.narrative,
    required this.nextAction,
    required this.formatLabel,
    required this.accent,
    this.photoFinishBase64,
  });

  final ShareableAthleteCardType type;
  final String title;
  final String headline;
  final String primaryMetric;
  final String secondaryMetric;
  final String narrative;
  final String nextAction;
  final String formatLabel;
  final Color accent;
  final String? photoFinishBase64;
}
