import '../../models/shareable_athlete_card_models.dart';
import '../../models/widget_studio_models.dart';

class CreatorSurfaceService {
  const CreatorSurfaceService();

  List<CreatorExportSurface> build({
    required List<ShareableAthleteCard> cards,
  }) {
    return cards.map(_toSurface).toList(growable: false);
  }

  CreatorExportSurface _toSurface(ShareableAthleteCard card) {
    final family = switch (card.formatLabel) {
      'IG Story' => SurfaceFamily.instagramStory,
      'IG Portrait' => SurfaceFamily.instagramPortrait,
      'TikTok Vertical' => SurfaceFamily.tiktokVertical,
      'Community Proof' => SurfaceFamily.communityProof,
      _ => SurfaceFamily.instagramStory,
    };
    return CreatorExportSurface(
      id: 'creator_${card.type.name}',
      title: card.title,
      family: family,
      headline: card.headline,
      primaryMetric: card.primaryMetric,
      secondaryMetric: card.secondaryMetric,
      narrative: card.narrative,
      nextAction: card.nextAction,
      caption:
          '${card.title}: ${card.headline}. ${card.narrative} ${card.nextAction}',
      accent: card.accent,
    );
  }
}
