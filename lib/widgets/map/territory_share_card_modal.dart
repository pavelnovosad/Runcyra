import 'dart:math' as math;
import '../cyra/modal_semantics_scope.dart';
import 'dart:ui' as ui;

import '../../localization/app_strings.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:latlong2/latlong.dart' as ll;
import 'package:share_plus/share_plus.dart';

import '../../models/map/territory_models.dart';
import '../../services/haptic_service.dart';
import '../../theme/app_motion.dart';
import '../../theme/app_theme.dart';

class TerritoryShareCardModal extends StatefulWidget {
  final CapturedTerritory territory;
  final double stolenAreaM2;
  final List<String> affectedRivals;
  final String? celebrationTitle;

  const TerritoryShareCardModal({
    super.key,
    required this.territory,
    this.stolenAreaM2 = 0.0,
    this.affectedRivals = const [],
    this.celebrationTitle,
  });

  static Future<void> show({
    required BuildContext context,
    required CapturedTerritory territory,
    double stolenAreaM2 = 0.0,
    List<String> affectedRivals = const [],
    String? celebrationTitle,
  }) {
    return showCyraModalBottomSheet<void>(
      context: context,
      semanticLabel: 'Territory share card'.tr(context),
      isScrollControlled: true,
      backgroundColor: const Color(0xFF101216),
      barrierColor: Colors.black.withValues(alpha: 0.72),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (_) => TerritoryShareCardModal(
        territory: territory,
        stolenAreaM2: stolenAreaM2,
        affectedRivals: affectedRivals,
        celebrationTitle: celebrationTitle,
      ),
    );
  }

  @override
  State<TerritoryShareCardModal> createState() =>
      _TerritoryShareCardModalState();
}

class _TerritoryShareCardModalState extends State<TerritoryShareCardModal>
    with SingleTickerProviderStateMixin {
  final GlobalKey _repaintKey = GlobalKey();
  late final AnimationController _animController;
  late final Animation<double> _progress;
  bool _isSharing = false;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 750),
    );
    _progress = CurvedAnimation(
      parent: _animController,
      curve: Curves.easeOutCubic,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (AppMotion.reduced(context)) {
      _animController.value = 1.0;
    } else if (_animController.status == AnimationStatus.dismissed) {
      _animController.forward();
    }
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  Future<void> _shareCard() async {
    if (_isSharing) return;
    setState(() => _isSharing = true);
    HapticService.selection();

    try {
      final boundary =
          _repaintKey.currentContext?.findRenderObject()
              as RenderRepaintBoundary?;
      if (boundary != null) {
        final image = await boundary.toImage(pixelRatio: 3.0);
        final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
        if (byteData != null) {
          final pngBytes = byteData.buffer.asUint8List();
          final t = widget.territory;
          final caption = widget.stolenAreaM2 > 0
              ? 'Claimed {name} ({area}) and stole {stolen} on Runcyra!'
                    .tr()
                    .replaceAll('{name}', t.name)
                    .replaceAll('{area}', t.formattedArea)
                    .replaceAll(
                      '{stolen}',
                      formatTerritoryArea(widget.stolenAreaM2),
                    )
              : 'My territory {name} ({area}) on Runcyra!'
                    .tr()
                    .replaceAll('{name}', t.name)
                    .replaceAll('{area}', t.formattedArea);
          await SharePlus.instance.share(
            ShareParams(
              files: [
                XFile.fromData(
                  pngBytes,
                  mimeType: 'image/png',
                  name: 'runcyra_uzemi_${t.id}.png',
                ),
              ],
              text: caption,
            ),
          );
        }
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          SnackBar(
            content: Text('Could not prepare share card.'.tr()),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSharing = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.territory;
    final accent = t.color;

    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.22),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            if (widget.celebrationTitle != null) ...[
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: accent.withValues(alpha: 0.50)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.auto_awesome_rounded, color: accent, size: 14),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Semantics(
                        header: true,
                        headingLevel: 3,
                        child: Text(
                          widget.celebrationTitle!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.0,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 14),
            RepaintBoundary(
              key: _repaintKey,
              child: AnimatedBuilder(
                animation: _progress,
                builder: (context, _) {
                  final val = _progress.value.clamp(0.0, 1.0);
                  final displayArea = val >= 0.99
                      ? t.formattedArea
                      : formatTerritoryArea(t.areaM2 * val);

                  return Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(24),
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          const Color(0xFF141820),
                          accent.withValues(alpha: 0.22),
                          const Color(0xFF0A0C10),
                        ],
                      ),
                      border: Border.all(
                        color: accent.withValues(alpha: 0.45),
                        width: 1.2,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: accent.withValues(alpha: 0.22),
                          blurRadius: 24,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: accent.withValues(alpha: 0.20),
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: accent.withValues(alpha: 0.55),
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.shield_rounded,
                                      color: accent,
                                      size: 13,
                                    ),
                                    const SizedBox(width: 5),
                                    Flexible(
                                      child: Text(
                                        'RUNCYRA • TERRITORY'.tr(context),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: 1.1,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.08),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                t.league.label.toUpperCase(),
                                style: const TextStyle(
                                  color: Colors.white70,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.9,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        SizedBox(
                          height: 165,
                          width: double.infinity,
                          child: Semantics(
                            image: true,
                            label:
                                'Territory silhouette for ${t.name}, defense level ${t.defenseLevel}',
                            child: ExcludeSemantics(
                              child: CustomPaint(
                                painter: TerritorySilhouettePainter(
                                  polygon: t.polygon,
                                  accent: accent,
                                  defenseLevel: t.defenseLevel,
                                  animationProgress: val,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          t.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.4,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          children: [
                            Flexible(
                              child: Text(
                                displayArea,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: accent,
                                  fontSize: 28,
                                  fontWeight: FontWeight.w900,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Text(
                              'Lv. ${t.defenseLevel} • ${t.tierLabel}',
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                        if (t.mergedZoneCount > 1) ...[
                          const SizedBox(height: 10),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(
                                0xFFF59E0B,
                              ).withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: const Color(
                                  0xFFF59E0B,
                                ).withValues(alpha: 0.45),
                              ),
                            ),
                            child: Text(
                              'Empire {count}× (+{pct}% bonus)'
                                  .tr(context)
                                  .replaceAll('{count}', '${t.mergedZoneCount}')
                                  .replaceAll(
                                    '{pct}',
                                    '${t.empireBonusPercent}',
                                  ),
                              style: const TextStyle(
                                color: Color(0xFFFCD34D),
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                        if (widget.stolenAreaM2 > 0) ...[
                          const SizedBox(height: 10),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(
                                0xFFEF4444,
                              ).withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: const Color(
                                  0xFFEF4444,
                                ).withValues(alpha: 0.4),
                              ),
                            ),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.bolt_rounded,
                                  color: Color(0xFFFCA5A5),
                                  size: 16,
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    '${'Stolen +{area}'.tr(context).replaceAll('{area}', formatTerritoryArea(widget.stolenAreaM2))}${widget.affectedRivals.isNotEmpty ? ' (${widget.affectedRivals.join(', ')})' : ''}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    style:
                        OutlinedButton.styleFrom(
                          foregroundColor: Colors.white70,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ).copyWith(
                          side: AppTheme.focusableBorderSide(
                            AppTheme.controlBorder,
                          ),
                        ),
                    child: Text(
                      'Close'.tr(context),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: FilledButton.icon(
                    onPressed: _isSharing ? null : _shareCard,
                    style: AppTheme.filledButtonStyleFor(
                      accent,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    icon: _isSharing
                        ? SizedBox(
                            width: 16,
                            height: 16,
                            child: Semantics(
                              liveRegion: true,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                semanticsLabel: 'Loading'.tr(),
                                color: AppTheme.onSurfaceForBackground(accent),
                              ),
                            ),
                          )
                        : const Icon(Icons.ios_share_rounded, size: 18),
                    label: Text(
                      (_isSharing ? 'Preparing...' : 'Share card').tr(context),
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class TerritorySilhouettePainter extends CustomPainter {
  const TerritorySilhouettePainter({
    required this.polygon,
    required this.accent,
    required this.defenseLevel,
    this.animationProgress = 1.0,
    this.showGrid = true,
  });

  final List<ll.LatLng> polygon;
  final Color accent;
  final int defenseLevel;
  final double animationProgress;
  final bool showGrid;

  @override
  void paint(Canvas canvas, Size size) {
    if (showGrid) {
      final gridPaint = Paint()
        ..color = Colors.white.withValues(alpha: 0.06)
        ..strokeWidth = 1;
      const step = 28.0;
      for (double x = 0; x <= size.width; x += step) {
        canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
      }
      for (double y = 0; y <= size.height; y += step) {
        canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
      }
    }

    if (polygon.length < 3) return;

    double minLat = polygon.first.latitude;
    double maxLat = polygon.first.latitude;
    double minLng = polygon.first.longitude;
    double maxLng = polygon.first.longitude;
    for (final p in polygon.skip(1)) {
      minLat = math.min(minLat, p.latitude);
      maxLat = math.max(maxLat, p.latitude);
      minLng = math.min(minLng, p.longitude);
      maxLng = math.max(maxLng, p.longitude);
    }

    final spanLat = math.max(1e-6, maxLat - minLat);
    final spanLng = math.max(1e-6, maxLng - minLng);
    const pad = 16.0;
    final drawW = size.width - pad * 2;
    final drawH = size.height - pad * 2;
    final scale = math.min(drawW / spanLng, drawH / spanLat);
    final offsetX = (size.width - spanLng * scale) * 0.5;
    final offsetY = (size.height - spanLat * scale) * 0.5;

    final path = Path();
    double cx = 0;
    double cy = 0;
    for (int i = 0; i < polygon.length; i++) {
      final p = polygon[i];
      final x = offsetX + (p.longitude - minLng) * scale;
      final y = size.height - (offsetY + (p.latitude - minLat) * scale);
      cx += x;
      cy += y;
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    path.close();
    cx /= polygon.length;
    cy /= polygon.length;

    final prog = animationProgress.clamp(0.0, 1.0);
    Path strokePath = path;
    if (prog < 1.0) {
      final animated = Path();
      for (final metric in path.computeMetrics()) {
        animated.addPath(
          metric.extractPath(0.0, metric.length * prog),
          Offset.zero,
        );
      }
      strokePath = animated;
    }

    final fillPaint = Paint()
      ..color = accent.withValues(alpha: 0.30 * prog)
      ..style = PaintingStyle.fill;
    final glowPaint = Paint()
      ..color = accent.withValues(alpha: 0.38)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 8
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8);
    final strokePaint = Paint()
      ..color = accent
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6 + (defenseLevel - 1) * 0.3
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    canvas.drawPath(strokePath, glowPaint);
    if (prog > 0.05) {
      canvas.drawPath(path, fillPaint);
    }
    canvas.drawPath(strokePath, strokePaint);

    if (prog > 0.25) {
      final dotAlpha = ((prog - 0.25) / 0.75).clamp(0.0, 1.0);
      canvas.drawCircle(
        Offset(cx, cy),
        7,
        Paint()..color = accent.withValues(alpha: 0.35 * dotAlpha),
      );
      canvas.drawCircle(
        Offset(cx, cy),
        4,
        Paint()..color = Colors.white.withValues(alpha: dotAlpha),
      );
    }
  }

  @override
  bool shouldRepaint(covariant TerritorySilhouettePainter oldDelegate) {
    return oldDelegate.polygon != polygon ||
        oldDelegate.accent != accent ||
        oldDelegate.defenseLevel != defenseLevel ||
        oldDelegate.animationProgress != animationProgress ||
        oldDelegate.showGrid != showGrid;
  }
}
