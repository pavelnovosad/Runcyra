import 'package:flutter/material.dart';

import '../../models/athlete_identity_profile.dart';
import '../../models/challenge_hub_models.dart';
import '../../models/shareable_athlete_card_models.dart';
import '../../models/social_engagement_models.dart';
import '../../models/training_session.dart';
import '../../models/user_profile.dart';
import '../equipment_intelligence_service.dart';
import '../../models/equipment_intelligence_models.dart';

class ShareableAthleteCardService {
  const ShareableAthleteCardService();

  List<ShareableAthleteCard> build({
    required AthleteIdentityProfile identity,
    required List<TrainingSession> sessions,
    required ChallengeHubSnapshot challenges,
    required SocialEngagementSnapshot social,
    required int streakDays,
    String? latestPhotoFinish,
    List<EquipmentItem>? equipment,
  }) {
    final cards = <ShareableAthleteCard>[];
    final sorted = [...sessions]
      ..sort((a, b) => b.dateTime.compareTo(a.dateTime));
    final latest = sorted.isEmpty ? null : sorted.first;
    final latestRace = sorted.where((session) => session.isRace).firstOrNull;
    final longRun = sorted
        .where((session) => session.distance >= 15)
        .firstOrNull;

    if (latestRace != null) {
      cards.add(
        ShareableAthleteCard(
          type: ShareableAthleteCardType.postRaceStory,
          title: 'Post-race story',
          headline: identity.seasonTarget,
          primaryMetric:
              '${latestRace.activityType.displayName} ${latestRace.distance.toStringAsFixed(latestRace.distance >= 10 ? 0 : 1)} km',
          secondaryMetric: latestRace.duration.inMinutes >= 60
              ? '${latestRace.duration.inHours}h ${latestRace.duration.inMinutes % 60}m'
              : '${latestRace.duration.inMinutes} min',
          narrative:
              'This effort matters because it moves the season story forward, not because it merely adds another activity tile.',
          nextAction:
              'Tomorrow: turn the result into one clean recovery and one concrete learning point.',
          formatLabel: 'IG Story',
          accent: const Color(0xFFF97316),
        ),
      );
    }

    if (longRun != null) {
      cards.add(
        ShareableAthleteCard(
          type: ShareableAthleteCardType.longRunProof,
          title: 'Long run proof',
          headline: identity.athleteType,
          primaryMetric:
              '${longRun.distance.toStringAsFixed(longRun.distance >= 10 ? 0 : 1)} km',
          secondaryMetric:
              '${longRun.duration.inHours}h ${longRun.duration.inMinutes % 60}m',
          narrative:
              'The point of a long run card is durability proof: what you can absorb, not just what you can survive.',
          nextAction:
              'Next move: support the load with fuel, sleep, and a calmer follow-up day.',
          formatLabel: 'TikTok Vertical',
          accent: const Color(0xFF22C55E),
        ),
      );
    }

    cards.add(
      ShareableAthleteCard(
        type: ShareableAthleteCardType.streakMeaning,
        title: 'Streak with meaning',
        headline: identity.primaryGoal,
        primaryMetric: '$streakDays-day streak',
        secondaryMetric: identity.recoveryBias,
        narrative:
            'A streak matters only when it points to a behavior identity: discipline, recovery, or fuel consistency.',
        nextAction:
            'Make tomorrow’s streak touch as easy to repeat as possible.',
        formatLabel: 'IG Portrait',
        accent: const Color(0xFF38BDF8),
      ),
    );

    cards.add(
      ShareableAthleteCard(
        type: ShareableAthleteCardType.challengeWin,
        title: 'Challenge pressure',
        headline: social.sharedMission.title,
        primaryMetric: '${challenges.momentumScore}/100 momentum',
        secondaryMetric: social.sharedMission.progressLabel,
        narrative:
            'Challenge cards should show shared momentum and mission pressure, not just unlocked badges.',
        nextAction:
            'Use the next workout or recovery action to move the mission before the weekly reset.',
        formatLabel: 'Community Proof',
        accent: const Color(0xFF8B5CF6),
      ),
    );

    if (social.rival != null) {
      cards.add(
        ShareableAthleteCard(
          type: ShareableAthleteCardType.communityProof,
          title: 'Rival chase',
          headline: social.rival!.displayName,
          primaryMetric: '${social.rival!.overallGap} OVR gap',
          secondaryMetric: '${social.club.clubName} #${social.club.position}',
          narrative:
              'Community proof gets stronger when the athlete can point to a real rival and a real club ladder.',
          nextAction:
              'Close the gap with one better session, one better recovery day, or one smarter race execution.',
          formatLabel: 'IG Story',
          accent: const Color(0xFFEF4444),
        ),
      );
    }

    if (latestPhotoFinish != null && latestPhotoFinish.isNotEmpty) {
      cards.add(
        ShareableAthleteCard(
          type: ShareableAthleteCardType.photoFinish,
          title: 'Photo finish proof',
          headline: 'Timing cross validation',
          primaryMetric: latestRace != null
              ? '${latestRace.distance.toStringAsFixed(0)}m race'
              : '100m race',
          secondaryMetric: 'Official timing',
          narrative:
              'Real-time slit-scan camera validation of the exact millisecond crossing.',
          nextAction: 'Save or share the official TV finish strip.',
          formatLabel: 'TV Broadcast',
          accent: const Color(0xFFEAB308), // Gold accent
          photoFinishBase64: latestPhotoFinish,
        ),
      );
    }

    // New Shoe Stats / Rotation Card
    final activeRunningShoes = (equipment ?? const <EquipmentItem>[])
        .where(
          (e) =>
              !e.isRetired &&
              (e.category == EquipmentCategory.runningShoes ||
                  e.category == EquipmentCategory.spikes),
        )
        .toList();

    if (activeRunningShoes.isNotEmpty) {
      final eqSnapshot = const EquipmentIntelligenceService().build(
        equipment: equipment ?? const <EquipmentItem>[],
        sessions: sessions,
      );

      final highestId = eqSnapshot.highestMileageEquipmentId;
      final dominantShoe = activeRunningShoes.firstWhere(
        (e) => e.id == highestId,
        orElse: () => activeRunningShoes.first,
      );

      final usage = eqSnapshot.usageByEquipmentId[dominantShoe.id];
      final distanceKm = usage?.displayDistanceKm ?? dominantShoe.totalDistance;
      final cushioning = usage?.cushioningIntegrity ?? 1.0;

      String statusLabel = 'Healthy';
      if (cushioning <= 0.20) {
        statusLabel = 'Replacement limit';
      } else if (cushioning <= 0.40) {
        statusLabel = 'Approaching limit';
      }

      final rotationSignal = eqSnapshot.signals.firstWhere(
        (s) =>
            s.title.contains('Rotation') ||
            s.title.contains('rotac') ||
            s.title.contains('kandidát'),
        orElse: () => eqSnapshot.signals.isNotEmpty
            ? eqSnapshot.signals.first
            : const EquipmentIntelligenceSignal(
                title: '🔄 Shoe rotation',
                detail:
                    'Rotating shoes reduces injury risk by up to 39% and extends foam life.',
                tone: EquipmentIntelligenceSignalTone.opportunity,
              ),
      );

      cards.add(
        ShareableAthleteCard(
          type: ShareableAthleteCardType.equipmentStats,
          title: 'Shoe rotation stats',
          headline: dominantShoe.name,
          primaryMetric: '${distanceKm.toStringAsFixed(0)} km',
          secondaryMetric:
              'Cushioning: ${(cushioning * 100).toStringAsFixed(0)}% ($statusLabel)',
          narrative: rotationSignal.detail,
          nextAction:
              'Recommendation: Rotate shoes to reduce joint strain and balance biomechanics.',
          formatLabel: 'IG Story',
          accent: dominantShoe.brand?.color ?? const Color(0xFF10B981),
        ),
      );
    }

    if (latest == null) {
      return cards;
    }

    return cards.take(7).toList(growable: false);
  }
}
