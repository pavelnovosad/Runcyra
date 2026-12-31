import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../localization/app_strings.dart';
import '../models/shareable_athlete_card_models.dart';
import '../services/haptic_service.dart';
import '../services/preferences/unit_preferences_service.dart';
import '../widgets/social/cinematic_reel_story_modal.dart';
import 'profile/athlete_holographic_trophy_screen.dart';
import '../widgets/cyra/cyra.dart';

class ShareableAthleteCardsScreen extends StatelessWidget {
  const ShareableAthleteCardsScreen({
    super.key,
    required this.cards,
    required this.athleteName,
    required this.onOpenCreatorMode,
  });

  final List<ShareableAthleteCard> cards;
  final String athleteName;
  final VoidCallback onOpenCreatorMode;

  @override
  Widget build(BuildContext context) {
    return CyraScaffold(
      routeTitle: 'Athlete Cards',
      body: CustomScrollView(
        physics: AppMotion.bouncingScroll,
        slivers: [
          CyraSliverNavigationBar(
            largeTitle: 'Shareable athlete cards'.tr(),
            eyebrow:
                '{n} creator-ready surface|{n} creator-ready surfaces|{n} creator-ready surfaces'
                    .trPlural(cards.length),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 18),
              child: _Hero(
                athleteName: athleteName,
                cardsCount: cards.length,
                onOpenCreatorMode: onOpenCreatorMode,
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
            sliver: SliverList.builder(
              itemCount: cards.length,
              itemBuilder: (context, index) => Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: _ShareableCardTile(
                  card: cards[index],
                  athleteName: athleteName,
                  onOpenCreatorMode: onOpenCreatorMode,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero({
    required this.athleteName,
    required this.cardsCount,
    required this.onOpenCreatorMode,
  });

  final String athleteName;
  final int cardsCount;
  final VoidCallback onOpenCreatorMode;

  @override
  Widget build(BuildContext context) {
    return CyraCard(
      tone: CyraCardTone.dark,
      radius: 28,
      elevation: CyraElevation.e2,
      padding: const EdgeInsets.all(22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          CyraBadge(
            label:
                '{n} creator-ready surface|{n} creator-ready surfaces|{n} creator-ready surfaces'
                    .trPlural(cardsCount),
            accent: const Color(0xFF38BDF8),
            variant: CyraBadgeVariant.glow,
          ),
          const SizedBox(height: 12),
          Text(
            '{athlete} already has enough live proof to turn progress into social output.'
                .trWith({'athlete': athleteName}),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 22,
              fontWeight: FontWeight.w900,
              letterSpacing: -0.3,
              height: 1.2,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'The point of this board is not generic sharing. It gives the athlete a short list of outputs that already have narrative tension, useful proof, and a next move.'
                .tr(),
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.74),
              fontSize: 13,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 18),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              CyraButton(
                label: '3D Card & Hall of Fame'.tr(context),
                icon: Icons.workspace_premium_rounded,
                variant: CyraButtonVariant.primary,
                accent: const Color(0xFFFFD700),
                onPressed: () {
                  HapticService.selection();
                  Navigator.push(
                    context,
                    cyraPageRoute(
                      routeName: '/athlete_holographic_trophy_screen',
                      title: 'Athlete Holographic Trophy',
                      builder: (_) => AthleteHolographicTrophyScreen(
                        athleteName: athleteName,
                      ),
                    ),
                  );
                },
              ),
              CyraButton(
                label: 'Open creator mode'.tr(),
                icon: Icons.auto_awesome_rounded,
                variant: CyraButtonVariant.secondary,
                accent: const Color(0xFF38BDF8),
                onPressed: () {
                  HapticService.selection();
                  onOpenCreatorMode();
                },
              ),
              CyraButton(
                label: '9:16 Story Studio'.tr(),
                icon: Icons.movie_creation_outlined,
                variant: CyraButtonVariant.ghost,
                accent: const Color(0xFF00D1FA),
                onPressed: () {
                  HapticService.selection();
                  CinematicReelStoryModal.show(
                    context,
                    athleteName: athleteName,
                    activityTitle: 'Threshold Progression 10K',
                    distanceKm: 10.24,
                    paceFormatted: UnitPreferencesService.instance
                        .formatPaceSecondsPerKm(258),
                    durationFormatted: '44:02',
                    powerWatts: 295,
                    bpm: 165,
                    accentColor: const Color(0xFF00D1FA),
                  );
                },
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ShareableCardTile extends StatefulWidget {
  const _ShareableCardTile({
    required this.card,
    required this.athleteName,
    required this.onOpenCreatorMode,
  });

  final ShareableAthleteCard card;
  final String athleteName;
  final VoidCallback onOpenCreatorMode;

  @override
  State<_ShareableCardTile> createState() => _ShareableCardTileState();
}

class _ShareableCardTileState extends State<_ShareableCardTile> {
  String? _cachedPhotoBase64;
  Uint8List? _cachedPhotoBytes;

  Uint8List? _getDecodedPhoto(String? b64) {
    if (b64 == null || b64.isEmpty) {
      _cachedPhotoBase64 = null;
      _cachedPhotoBytes = null;
      return null;
    }
    if (_cachedPhotoBase64 == b64 && _cachedPhotoBytes != null) {
      return _cachedPhotoBytes;
    }
    _cachedPhotoBase64 = b64;
    _cachedPhotoBytes = base64Decode(b64);
    return _cachedPhotoBytes;
  }

  @override
  Widget build(BuildContext context) {
    final card = widget.card;
    final photoBytes = _getDecodedPhoto(card.photoFinishBase64);
    return CyraCard(
      tone: CyraCardTone.dark,
      radius: 20,
      elevation: CyraElevation.e1,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      card.title.tr(),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.2,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      card.headline.tr(),
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.70),
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              CyraBadge(
                label: card.formatLabel.tr(),
                accent: card.accent,
                variant: CyraBadgeVariant.subtle,
              ),
            ],
          ),
          if (photoBytes != null) ...[
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              height: 120,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: card.accent.withValues(alpha: 0.3),
                  width: 0.8,
                ),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(13),
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: Image.memory(
                        photoBytes,
                        fit: BoxFit.cover,
                        cacheWidth: 960,
                        semanticLabel: 'Photo finish card image',
                      ),
                    ),
                    Center(
                      child: Container(
                        width: 1.5,
                        color: Colors.red.withValues(alpha: 0.8),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 14),
          Row(
            children: <Widget>[
              Expanded(
                child: _Metric(
                  label: 'Primary',
                  value: card.primaryMetric,
                  accent: card.accent,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _Metric(
                  label: 'Secondary',
                  value: card.secondaryMetric,
                  accent: Colors.white,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            card.narrative.tr(),
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.76),
              fontSize: 13,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            card.nextAction.tr(),
            style: TextStyle(
              color: card.accent,
              fontSize: 12,
              height: 1.4,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: CyraButton(
                  label: 'Transparent sticker'.tr(context),
                  icon: Icons.layers_outlined,
                  variant: CyraButtonVariant.primary,
                  accent: card.accent,
                  onPressed: () {
                    HapticService.selection();
                    _TransparentStickerExportModal.show(
                      context,
                      card: card,
                      athleteName: widget.athleteName,
                    );
                  },
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: CyraButton(
                  label: 'Creator mode'.tr(),
                  icon: Icons.ios_share_rounded,
                  variant: CyraButtonVariant.secondary,
                  accent: card.accent,
                  onPressed: () {
                    HapticService.selection();
                    widget.onOpenCreatorMode();
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({
    required this.label,
    required this.value,
    required this.accent,
  });

  final String label;
  final String value;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return CyraCard(
      tone: CyraCardTone.dark,
      radius: 14,
      elevation: CyraElevation.e0,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            label.tr(),
            style: TextStyle(
              color: accent,
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.6,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            value.tr(),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.w800,
              height: 1.25,
              fontFeatures: [ui.FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class _TransparentStickerExportModal extends StatefulWidget {
  const _TransparentStickerExportModal({
    required this.card,
    required this.athleteName,
  });

  final ShareableAthleteCard card;
  final String athleteName;

  static Future<void> show(
    BuildContext context, {
    required ShareableAthleteCard card,
    required String athleteName,
  }) {
    return showCyraModalBottomSheet<void>(
      context: context,
      semanticLabel: 'Sticker export'.tr(context),
      isScrollControlled: true,
      backgroundColor: const Color(0xFF0E1016),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (_) =>
          _TransparentStickerExportModal(card: card, athleteName: athleteName),
    );
  }

  @override
  State<_TransparentStickerExportModal> createState() =>
      _TransparentStickerExportModalState();
}

class _TransparentStickerExportModalState
    extends State<_TransparentStickerExportModal> {
  final GlobalKey _stickerKey = GlobalKey();
  bool _isExporting = false;

  Future<void> _exportTransparentPng() async {
    if (_isExporting) return;
    setState(() => _isExporting = true);
    HapticService.medium();

    try {
      await WidgetsBinding.instance.endOfFrame;
      final boundary =
          _stickerKey.currentContext?.findRenderObject()
              as RenderRepaintBoundary?;
      if (boundary == null) {
        throw Exception('Sticker is not ready to export.'.tr());
      }

      final image = await boundary.toImage(pixelRatio: 3.0);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) {
        throw Exception('Failed to render PNG.'.tr());
      }
      final bytes = byteData.buffer.asUint8List();

      final tempDir = await getTemporaryDirectory();
      final fileName =
          'runcyra_sticker_${DateTime.now().millisecondsSinceEpoch}.png';
      final file = File('${tempDir.path}/$fileName');
      await file.writeAsBytes(bytes, flush: true);

      Rect? origin;
      if (!kIsWeb && mounted) {
        final box = context.findRenderObject() as RenderBox?;
        if (box != null && box.hasSize) {
          origin = box.localToGlobal(Offset.zero) & box.size;
        }
      }

      await SharePlus.instance.share(
        ShareParams(
          files: <XFile>[
            XFile(file.path, mimeType: 'image/png', name: fileName),
          ],
          subject: 'RunCyra • ${widget.card.title}',
          text: '${widget.athleteName} • ${widget.card.headline}',
          sharePositionOrigin: origin,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Transparent sticker export failed: {error}'
                .tr(context)
                .replaceAll('{error}', '$e'),
          ),
          backgroundColor: const Color(0xFF1E1E22),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isExporting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final card = widget.card;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Semantics(
              header: true,
              headingLevel: 2,
              child: Text(
                'TRANSPARENT STICKER (IG / TIKTOK)'.tr(context),
                style: const TextStyle(
                  color: Color(0xFF38BDF8),
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.2,
                ),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Clear PNG without background, ready for a race photo or video.'
                  .tr(context),
              style: const TextStyle(color: Color(0xFF8E8E93), fontSize: 12.5),
            ),
            const SizedBox(height: 16),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                gradient: const LinearGradient(
                  colors: [Color(0xFF151923), Color(0xFF1D2230)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
              ),
              child: Center(
                child: RepaintBoundary(
                  key: _stickerKey,
                  child: Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0A0D14).withValues(alpha: 0.68),
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(
                        color: card.accent.withValues(alpha: 0.65),
                        width: 1.4,
                      ),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'RUNCYRA',
                              style: TextStyle(
                                color: card.accent,
                                fontSize: 11,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 1.6,
                              ),
                            ),
                            Text(
                              widget.athleteName.toUpperCase(),
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.78),
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.9,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(
                          card.title.tr(),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.3,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'PRIMARY METRIC'.tr(context),
                                    style: TextStyle(
                                      color: card.accent,
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 0.8,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    card.primaryMetric.tr(),
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 20,
                                      fontWeight: FontWeight.w900,
                                      fontFeatures: [
                                        ui.FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'CONTEXT'.tr(context),
                                    style: TextStyle(
                                      color: Colors.white.withValues(
                                        alpha: 0.6,
                                      ),
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 0.8,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    card.secondaryMetric.tr(),
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 16,
                                      fontWeight: FontWeight.w800,
                                      fontFeatures: [
                                        ui.FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 18),
            CyraButton(
              label:
                  (_isExporting
                          ? 'Exporting PNG...'
                          : 'Share transparent PNG sticker')
                      .tr(context),
              icon: Icons.ios_share_rounded,
              variant: CyraButtonVariant.primary,
              accent: card.accent,
              expand: true,
              onPressed: _isExporting ? null : _exportTransparentPng,
            ),
          ],
        ),
      ),
    );
  }
}
