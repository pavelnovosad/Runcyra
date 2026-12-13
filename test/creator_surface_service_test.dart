import 'package:athletics_app/models/shareable_athlete_card_models.dart';
import 'package:athletics_app/models/widget_studio_models.dart';
import 'package:athletics_app/services/share/creator_surface_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('CreatorSurfaceService', () {
    test('maps athlete cards into creator export surfaces', () {
      final service = CreatorSurfaceService();

      final surfaces = service.build(
        cards: const <ShareableAthleteCard>[
          ShareableAthleteCard(
            type: ShareableAthleteCardType.postRaceStory,
            title: 'Post-race story',
            headline: 'Breakthrough PB',
            primaryMetric: '10.21',
            secondaryMetric: '100m final',
            narrative: 'The result changed the season story.',
            nextAction: 'Recover and sharpen tomorrow.',
            formatLabel: 'IG Story',
            accent: Color(0xFFF97316),
          ),
          ShareableAthleteCard(
            type: ShareableAthleteCardType.challengeWin,
            title: 'Challenge pressure',
            headline: 'Club mission',
            primaryMetric: '78/100 momentum',
            secondaryMetric: '4/5 sessions',
            narrative: 'The mission is still alive.',
            nextAction: 'Close the week with one more session.',
            formatLabel: 'Community Proof',
            accent: Color(0xFF8B5CF6),
          ),
        ],
      );

      expect(surfaces, hasLength(2));
      expect(surfaces.first.family, SurfaceFamily.instagramStory);
      expect(surfaces.first.caption, contains('Breakthrough PB'));
      expect(surfaces.last.family, SurfaceFamily.communityProof);
      expect(surfaces.last.nextAction, contains('one more session'));
    });
  });
}
