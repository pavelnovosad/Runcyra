import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../models/equipment_catalog.dart';

/// Druh siluety, kterou pro položku vykreslíme. Katalog nemá obrázky, takže
/// každý kus dostane vlastní vektorovou siluetu odvozenou z kategorie a ID.
enum ItemArtKind {
  spike,
  trainer,
  block,
  singlet,
  suit,
  shorts,
  sock,
  sleeve,
  bib,
  tights,
  nutrition,
  wearable,
  avatar,
  hurdle,
  javelin,
  discus,
  shot,
  baton,
  pole,
  podium,
  drone,
  glasses,
  medal,
  chestPod,
  cap,
  gloves,
  gaiter,
  nasalStrip,
  headband,
  brace,
  earpieces,
  armWarmer,
  hydrationBelt,
  kinesioTape,
  gpsVest,
  achillesStrap,
  hipTags,
  wristSweatband,
  laurelCrown,
  proTape,
  iceCollar,
  shinGuard,
  ankleChip,
  bicepBand,
  powerBelt,
  forearmGuard,
  coolingVest,
  shoulderBrace,
  oxygenMask,
  quadStrap,
  coolingShawl,
  hamstringBand,
  championshipSash,
  clavicleTape,
  aeroHood,
  lumbarTape,
  aerogelVest,
  patellaBand,
  hydrationVest,
}

ItemArtKind artKindOf(EquipItem item) {
  final lowerName = item.name.toLowerCase();
  switch (item.category) {
    case 'Spikes':
      return ItemArtKind.spike;
    case 'Shoes':
      if (lowerName.contains('racer') ||
          lowerName.contains('marathon') ||
          lowerName.contains('tempo')) {
        return ItemArtKind.trainer;
      }
      return ItemArtKind.spike;
    case 'TrainingShoe':
      return ItemArtKind.trainer;
    case 'Blocks':
      return ItemArtKind.block;
    case 'Singlet':
      return lowerName.contains('suit')
          ? ItemArtKind.suit
          : ItemArtKind.singlet;
    case 'Kit':
      return ItemArtKind.suit;
    case 'Shorts':
      if (lowerName.contains('tight') && !lowerName.contains('half')) {
        return ItemArtKind.tights;
      }
      return ItemArtKind.shorts;
    case 'Socks':
      return ItemArtKind.sock;
    case 'Sleeve':
      if (item.id.startsWith('watch_')) return ItemArtKind.wearable;
      if (item.id.startsWith('glasses_') || item.id.startsWith('visor_')) {
        return ItemArtKind.glasses;
      }
      if (item.id.startsWith('gloves_')) return ItemArtKind.gloves;
      if (item.id.startsWith('baton_')) return ItemArtKind.baton;
      if (item.id.startsWith('warmer_')) return ItemArtKind.armWarmer;
      if (item.id.startsWith('kinesio_')) return ItemArtKind.kinesioTape;
      if (item.id.startsWith('achilles_')) return ItemArtKind.achillesStrap;
      if (item.id.startsWith('sweatband_')) return ItemArtKind.wristSweatband;
      if (item.id.startsWith('protape_')) return ItemArtKind.proTape;
      if (item.id.startsWith('shinguard_')) return ItemArtKind.shinGuard;
      if (item.id.startsWith('bicepband_')) return ItemArtKind.bicepBand;
      if (item.id.startsWith('forearm_')) return ItemArtKind.forearmGuard;
      if (item.id.startsWith('shoulder_')) return ItemArtKind.shoulderBrace;
      if (item.id.startsWith('quadstrap_')) return ItemArtKind.quadStrap;
      if (item.id.startsWith('hamband_')) return ItemArtKind.hamstringBand;
      if (item.id.startsWith('clavtape_')) return ItemArtKind.clavicleTape;
      if (item.id.startsWith('lumbartape_')) return ItemArtKind.lumbarTape;
      if (item.id.startsWith('patella_')) return ItemArtKind.patellaBand;
      if (item.id.startsWith('knee_') ||
          item.id.startsWith('ankle_') ||
          item.id.startsWith('thigh_') ||
          item.id.startsWith('calf_') ||
          item.id.startsWith('elbow_') ||
          lowerName.contains('calf')) {
        return ItemArtKind.brace;
      }
      return ItemArtKind.sleeve;
    case 'Bib':
      if (item.id.startsWith('medal_')) return ItemArtKind.medal;
      if (item.id.startsWith('pod_')) return ItemArtKind.chestPod;
      if (item.id.startsWith('cap_')) return ItemArtKind.cap;
      if (item.id.startsWith('gaiter_')) return ItemArtKind.gaiter;
      if (item.id.startsWith('nasal_')) return ItemArtKind.nasalStrip;
      if (item.id.startsWith('headband_')) return ItemArtKind.headband;
      if (item.id.startsWith('earpieces_')) return ItemArtKind.earpieces;
      if (item.id.startsWith('belt_')) return ItemArtKind.hydrationBelt;
      if (item.id.startsWith('gps_')) return ItemArtKind.gpsVest;
      if (item.id.startsWith('hiptags_')) return ItemArtKind.hipTags;
      if (item.id.startsWith('laurel_')) return ItemArtKind.laurelCrown;
      if (item.id.startsWith('icecollar_')) return ItemArtKind.iceCollar;
      if (item.id.startsWith('chip_')) return ItemArtKind.ankleChip;
      if (item.id.startsWith('powerbelt_')) return ItemArtKind.powerBelt;
      if (item.id.startsWith('coolvest_')) return ItemArtKind.coolingVest;
      if (item.id.startsWith('oxymask_')) return ItemArtKind.oxygenMask;
      if (item.id.startsWith('shawl_')) return ItemArtKind.coolingShawl;
      if (item.id.startsWith('sash_')) return ItemArtKind.championshipSash;
      if (item.id.startsWith('hood_')) return ItemArtKind.aeroHood;
      if (item.id.startsWith('aerovest_')) return ItemArtKind.aerogelVest;
      if (item.id.startsWith('hydrovest_')) return ItemArtKind.hydrationVest;
      return ItemArtKind.bib;
    case 'Compression':
      return ItemArtKind.tights;
    case 'Nutrition':
      return ItemArtKind.nutrition;
    case 'Wearable':
      return ItemArtKind.wearable;
    case 'Avatar':
      return ItemArtKind.avatar;
    case 'Hurdles':
      return ItemArtKind.hurdle;
  }
  // Náčiní se rozlišuje podle ID — oštěp, disk, koule, kolík, tyč, pódium, dron.
  const implementKinds = <String, ItemArtKind>{
    'javelin': ItemArtKind.javelin,
    'discus': ItemArtKind.discus,
    'shot': ItemArtKind.shot,
    'baton': ItemArtKind.baton,
    'pole': ItemArtKind.pole,
    'podium': ItemArtKind.podium,
    'drone': ItemArtKind.drone,
  };
  for (final entry in implementKinds.entries) {
    if (item.id.startsWith(entry.key)) return entry.value;
  }
  return ItemArtKind.baton;
}

/// Vitrína jednoho kusu: rarita jako světlo za předmětem, silueta předmětu
/// a odlesk, který u legendárních kusů putuje po ploše.
class EquipmentItemArt extends StatelessWidget {
  const EquipmentItemArt({
    super.key,
    required this.item,
    this.sheen = 0,
    this.sheenAnimation,
    this.dimmed = false,
  });

  final EquipItem item;

  /// Statická fáze odlesku 0–1, když se nic neanimuje.
  final double sheen;

  /// Sdílená animace odlesku. Předává se paintéru jako `repaint`, takže
  /// překresluje jen plátno — ne celou kartu v mřížce.
  final Animation<double>? sheenAnimation;

  final bool dimmed;

  @override
  Widget build(BuildContext context) {
    // LimitedBox drží rozumnou velikost i tam, kde je výška neomezená;
    // bez explicitní velikosti by se plátno naopak smrsklo na nulu.
    return LimitedBox(
      maxWidth: 160,
      maxHeight: 160,
      child: ExcludeSemantics(
        child: RepaintBoundary(
          child: CustomPaint(
            // Bez explicitní velikosti by se plátno v loose constraints (Row,
            // Column bez stretch) smrsklo na nulu a předmět by zmizel.
            size: Size.infinite,
            painter: _ItemArtPainter(
              kind: artKindOf(item),
              accent: item.accent,
              rarity: kRarityColour[item.rarity] ?? const Color(0xFF8A9BB5),
              tier: kRarityTier[item.rarity] ?? 0,
              sheen: sheen,
              sheenAnimation: sheenAnimation,
              dimmed: dimmed,
            ),
            isComplex: true,
          ),
        ),
      ),
    );
  }
}

class _ItemArtPainter extends CustomPainter {
  _ItemArtPainter({
    required this.kind,
    required this.accent,
    required this.rarity,
    required this.tier,
    required double sheen,
    required this.sheenAnimation,
    required this.dimmed,
  }) : _staticSheen = sheen,
       super(repaint: sheenAnimation);

  final ItemArtKind kind;
  final Color accent;
  final Color rarity;
  final int tier;
  final Animation<double>? sheenAnimation;
  final bool dimmed;
  final double _staticSheen;

  double get sheen => sheenAnimation?.value ?? _staticSheen;

  @override
  void paint(Canvas canvas, Size size) {
    final centre = Offset(size.width / 2, size.height * 0.52);
    _paintStage(canvas, size, centre);

    // Předmět se kreslí v jednotkovém prostoru 100×100 a teprve pak se škáluje.
    final scale = math.min(size.width, size.height) / 100 * 0.86;
    canvas.save();
    canvas.translate(centre.dx, centre.dy);
    canvas.scale(scale);
    canvas.translate(-50, -50);
    _paintObject(canvas);
    canvas.restore();

    if (tier >= 4 && sheen > 0) _paintSheen(canvas, size);
  }

  // ── Pozadí vitríny ─────────────────────────────────────────────────────────
  void _paintStage(Canvas canvas, Size size, Offset centre) {
    final radius = math.max(size.width, size.height) * 0.62;
    final glow = Paint()
      ..shader = RadialGradient(
        colors: [
          rarity.withValues(alpha: dimmed ? 0.10 : 0.28),
          rarity.withValues(alpha: dimmed ? 0.03 : 0.10),
          Colors.transparent,
        ],
        stops: const [0, 0.45, 1],
      ).createShader(Rect.fromCircle(center: centre, radius: radius));
    canvas.drawCircle(centre, radius, glow);

    // Paprsky od epických kusů výš — čím vzácnější, tím výraznější reflektor.
    // Vyhasínají do ztracena, aby z nich nebyl tvrdý větrník.
    if (tier >= 2 && !dimmed) {
      final rays = Paint()
        ..blendMode = BlendMode.plus
        ..shader = RadialGradient(
          colors: [
            rarity.withValues(alpha: 0.10 + tier * 0.02),
            rarity.withValues(alpha: 0.04 + tier * 0.008),
            Colors.transparent,
          ],
          stops: const [0, 0.35, 1],
        ).createShader(Rect.fromCircle(center: centre, radius: radius));
      final count = 6 + tier * 2;
      for (var i = 0; i < count; i++) {
        final angle = i * math.pi * 2 / count + sheen * math.pi * 2 / count;
        final path = Path()
          ..moveTo(centre.dx, centre.dy)
          ..lineTo(
            centre.dx + math.cos(angle - 0.022) * radius,
            centre.dy + math.sin(angle - 0.022) * radius,
          )
          ..lineTo(
            centre.dx + math.cos(angle + 0.022) * radius,
            centre.dy + math.sin(angle + 0.022) * radius,
          )
          ..close();
        canvas.drawPath(path, rays);
      }
    }

    // Podstavec — kus musí na něčem stát, jinak levituje.
    final plinth = Rect.fromCenter(
      center: Offset(centre.dx, size.height * 0.86),
      width: size.width * 0.62,
      height: size.height * 0.12,
    );
    canvas.drawOval(
      plinth,
      Paint()
        ..shader = RadialGradient(
          colors: [
            rarity.withValues(alpha: dimmed ? 0.10 : 0.30),
            Colors.transparent,
          ],
        ).createShader(plinth),
    );
  }

  void _paintSheen(Canvas canvas, Size size) {
    final dx = (sheen * 2 - 0.5) * size.width;
    final rect = Rect.fromLTWH(
      dx - size.width * 0.22,
      0,
      size.width * 0.44,
      size.height,
    );
    canvas.drawRect(
      rect,
      Paint()
        ..blendMode = BlendMode.plus
        ..shader = LinearGradient(
          colors: [
            Colors.transparent,
            Colors.white.withValues(alpha: 0.10),
            Colors.transparent,
          ],
        ).createShader(rect),
    );
  }

  // ── Předměty ───────────────────────────────────────────────────────────────
  Paint get _body => Paint()
    ..shader = LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [
        Color.lerp(accent, Colors.white, dimmed ? 0.0 : 0.24)!,
        Color.lerp(accent, Colors.black, 0.42)!,
      ],
    ).createShader(const Rect.fromLTWH(0, 0, 100, 100));

  Paint get _dark =>
      Paint()..color = const Color(0xFF0B1018).withValues(alpha: 0.92);

  Paint _line([double width = 1.6, double alpha = 0.55]) => Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round
    ..color = Colors.white.withValues(alpha: alpha);

  Paint _tint(double lighten, [double alpha = 1]) => Paint()
    ..color = Color.lerp(
      accent,
      Colors.white,
      lighten,
    )!.withValues(alpha: alpha);

  void _paintObject(Canvas canvas) {
    switch (kind) {
      case ItemArtKind.spike:
        _spike(canvas, spikes: true);
      case ItemArtKind.trainer:
        _spike(canvas, spikes: false);
      case ItemArtKind.block:
        _block(canvas);
      case ItemArtKind.singlet:
        _singlet(canvas, cropped: true);
      case ItemArtKind.suit:
        _singlet(canvas, cropped: false);
      case ItemArtKind.shorts:
        _shorts(canvas);
      case ItemArtKind.sock:
        _sock(canvas);
      case ItemArtKind.sleeve:
        _sleeve(canvas);
      case ItemArtKind.bib:
        _bib(canvas);
      case ItemArtKind.tights:
        _tights(canvas);
      case ItemArtKind.nutrition:
        _nutrition(canvas);
      case ItemArtKind.wearable:
        _wearable(canvas);
      case ItemArtKind.avatar:
        _avatar(canvas);
      case ItemArtKind.hurdle:
        _hurdle(canvas);
      case ItemArtKind.javelin:
        _javelin(canvas);
      case ItemArtKind.discus:
        _discus(canvas);
      case ItemArtKind.shot:
        _shot(canvas);
      case ItemArtKind.baton:
        _baton(canvas);
      case ItemArtKind.pole:
        _pole(canvas);
      case ItemArtKind.podium:
        _podium(canvas);
      case ItemArtKind.drone:
        _drone(canvas);
      case ItemArtKind.glasses:
        _glasses(canvas);
      case ItemArtKind.medal:
        _medal(canvas);
      case ItemArtKind.chestPod:
        _chestPod(canvas);
      case ItemArtKind.cap:
        _cap(canvas);
      case ItemArtKind.gloves:
        _gloves(canvas);
      case ItemArtKind.gaiter:
        _gaiter(canvas);
      case ItemArtKind.nasalStrip:
        _nasalStrip(canvas);
      case ItemArtKind.headband:
        _headband(canvas);
      case ItemArtKind.brace:
        _brace(canvas);
      case ItemArtKind.earpieces:
        _earpieces(canvas);
      case ItemArtKind.armWarmer:
        _armWarmer(canvas);
      case ItemArtKind.hydrationBelt:
        _hydrationBelt(canvas);
      case ItemArtKind.kinesioTape:
        _kinesioTape(canvas);
      case ItemArtKind.gpsVest:
        _gpsVest(canvas);
      case ItemArtKind.achillesStrap:
        _achillesStrap(canvas);
      case ItemArtKind.hipTags:
        _hipTags(canvas);
      case ItemArtKind.wristSweatband:
        _wristSweatband(canvas);
      case ItemArtKind.laurelCrown:
        _laurelCrown(canvas);
      case ItemArtKind.proTape:
        _proTape(canvas);
      case ItemArtKind.iceCollar:
        _iceCollar(canvas);
      case ItemArtKind.shinGuard:
        _shinGuard(canvas);
      case ItemArtKind.ankleChip:
        _ankleChip(canvas);
      case ItemArtKind.bicepBand:
        _bicepBand(canvas);
      case ItemArtKind.powerBelt:
        _powerBelt(canvas);
      case ItemArtKind.forearmGuard:
        _forearmGuard(canvas);
      case ItemArtKind.coolingVest:
        _coolingVest(canvas);
      case ItemArtKind.shoulderBrace:
        _shoulderBrace(canvas);
      case ItemArtKind.oxygenMask:
        _oxygenMask(canvas);
      case ItemArtKind.quadStrap:
        _quadStrap(canvas);
      case ItemArtKind.coolingShawl:
        _coolingShawl(canvas);
      case ItemArtKind.hamstringBand:
        _hamstringBand(canvas);
      case ItemArtKind.championshipSash:
        _championshipSash(canvas);
      case ItemArtKind.clavicleTape:
        _clavicleTape(canvas);
      case ItemArtKind.aeroHood:
        _aeroHood(canvas);
      case ItemArtKind.lumbarTape:
        _lumbarTape(canvas);
      case ItemArtKind.aerogelVest:
        _aerogelVest(canvas);
      case ItemArtKind.patellaBand:
        _patellaBand(canvas);
      case ItemArtKind.hydrationVest:
        _hydrationVest(canvas);
    }
  }

  void _spike(Canvas canvas, {required bool spikes}) {
    final upper = Path()
      ..moveTo(14, 62)
      ..cubicTo(18, 42, 34, 32, 50, 32)
      ..cubicTo(66, 32, 78, 40, 88, 54)
      ..lineTo(90, 62)
      ..lineTo(14, 62)
      ..close();
    canvas.drawPath(upper, _body);

    // Podrážka / karbonový plát.
    final sole = Path()
      ..moveTo(12, 62)
      ..lineTo(90, 62)
      ..cubicTo(92, 68, 88, 72, 80, 72)
      ..lineTo(20, 72)
      ..cubicTo(13, 72, 10, 68, 12, 62)
      ..close();
    canvas.drawPath(sole, Paint()..color = const Color(0xFF11161F));
    canvas.drawPath(
      sole,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = accent.withValues(alpha: 0.7),
    );

    // Šněrování.
    for (var i = 0; i < 4; i++) {
      final x = 40.0 + i * 11;
      canvas.drawLine(
        Offset(x, 40 + i * 1.5),
        Offset(x + 7, 50 + i * 1.2),
        _line(1.4, 0.5),
      );
    }
    canvas.drawCircle(const Offset(26, 50), 5, _tint(0.35, 0.55));

    if (spikes) {
      for (var i = 0; i < 5; i++) {
        final x = 24.0 + i * 11;
        canvas.drawPath(
          Path()
            ..moveTo(x - 2, 72)
            ..lineTo(x + 2, 72)
            ..lineTo(x, 79)
            ..close(),
          _tint(0.55),
        );
      }
    } else {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(14, 70, 76, 7),
          const Radius.circular(3),
        ),
        _tint(0.1, 0.8),
      );
    }
  }

  void _block(Canvas canvas) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(12, 66, 76, 8),
        const Radius.circular(4),
      ),
      _dark,
    );
    for (final spec in const [
      [30.0, 30.0, 34.0],
      [56.0, 44.0, 22.0],
    ]) {
      final path = Path()
        ..moveTo(spec[0], 66)
        ..lineTo(spec[0] + spec[2], 66)
        ..lineTo(spec[0] + spec[2] - 4, spec[1])
        ..lineTo(spec[0] + 6, spec[1] + 4)
        ..close();
      canvas.drawPath(path, _body);
      canvas.drawPath(path, _line(1.2, 0.35));
    }
    canvas.drawLine(
      const Offset(16, 70),
      const Offset(84, 70),
      _line(1.2, 0.25),
    );
  }

  void _singlet(Canvas canvas, {required bool cropped}) {
    final bottom = cropped ? 74.0 : 84.0;
    final path = Path()
      ..moveTo(34, 24)
      ..lineTo(46, 30)
      ..lineTo(54, 30)
      ..lineTo(66, 24)
      ..lineTo(76, 34)
      ..lineTo(68, 44)
      ..lineTo(68, bottom)
      ..lineTo(32, bottom)
      ..lineTo(32, 44)
      ..lineTo(24, 34)
      ..close();
    canvas.drawPath(path, _body);
    canvas.drawPath(path, _line(1.3, 0.30));
    // Výstřih.
    canvas.drawPath(
      Path()
        ..moveTo(46, 30)
        ..quadraticBezierTo(50, 37, 54, 30),
      _line(1.6, 0.5)..style = PaintingStyle.stroke,
    );
    canvas.drawRect(Rect.fromLTWH(44, bottom - 26, 12, 18), _tint(0.45, 0.28));
  }

  void _shorts(Canvas canvas) {
    final path = Path()
      ..moveTo(30, 34)
      ..lineTo(70, 34)
      ..lineTo(72, 70)
      ..lineTo(56, 70)
      ..lineTo(50, 50)
      ..lineTo(44, 70)
      ..lineTo(28, 70)
      ..close();
    canvas.drawPath(path, _body);
    canvas.drawPath(path, _line(1.3, 0.30));
    canvas.drawRect(const Rect.fromLTWH(30, 34, 40, 6), _tint(0.4, 0.4));
  }

  void _sock(Canvas canvas) {
    final path = Path()
      ..moveTo(38, 24)
      ..lineTo(58, 24)
      ..lineTo(58, 58)
      ..cubicTo(58, 68, 52, 72, 40, 72)
      ..lineTo(28, 72)
      ..cubicTo(24, 72, 24, 62, 30, 60)
      ..lineTo(38, 56)
      ..close();
    canvas.drawPath(path, _body);
    canvas.drawPath(path, _line(1.3, 0.30));
    canvas.drawRect(const Rect.fromLTWH(38, 24, 20, 7), _tint(0.45, 0.45));
  }

  void _sleeve(Canvas canvas) {
    final path = Path()
      ..moveTo(40, 22)
      ..lineTo(62, 22)
      ..lineTo(58, 76)
      ..lineTo(44, 76)
      ..close();
    canvas.drawPath(path, _body);
    canvas.drawPath(path, _line(1.3, 0.30));
    for (var i = 0; i < 3; i++) {
      canvas.drawLine(
        Offset(42.0 + i * 0.6, 34.0 + i * 14),
        Offset(60.0 - i * 0.6, 34.0 + i * 14),
        _line(1.1, 0.22),
      );
    }
  }

  void _bib(Canvas canvas) {
    final rect = RRect.fromRectAndRadius(
      const Rect.fromLTWH(26, 28, 48, 44),
      const Radius.circular(3),
    );
    canvas.drawRRect(rect, Paint()..color = const Color(0xFFF6F6F2));
    canvas.drawRRect(rect, _line(1.2, 0.35));
    canvas.drawRect(const Rect.fromLTWH(26, 62, 48, 10), _tint(0.0, 0.85));
    for (final corner in const [
      Offset(31, 33),
      Offset(69, 33),
      Offset(31, 67),
      Offset(69, 67),
    ]) {
      canvas.drawCircle(corner, 1.6, Paint()..color = const Color(0xFF8A9BB5));
    }
    canvas.drawRect(
      const Rect.fromLTWH(36, 40, 28, 16),
      Paint()..color = const Color(0xFF11161F),
    );
  }

  void _tights(Canvas canvas) {
    final path = Path()
      ..moveTo(32, 22)
      ..lineTo(68, 22)
      ..lineTo(66, 78)
      ..lineTo(55, 78)
      ..lineTo(50, 46)
      ..lineTo(45, 78)
      ..lineTo(34, 78)
      ..close();
    canvas.drawPath(path, _body);
    canvas.drawPath(path, _line(1.3, 0.30));
    canvas.drawRect(const Rect.fromLTWH(32, 22, 36, 6), _tint(0.4, 0.4));
  }

  void _nutrition(Canvas canvas) {
    final bottle = RRect.fromRectAndRadius(
      const Rect.fromLTWH(36, 30, 28, 46),
      const Radius.circular(7),
    );
    canvas.drawRRect(bottle, _body);
    canvas.drawRRect(bottle, _line(1.2, 0.28));
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(42, 20, 16, 12),
        const Radius.circular(3),
      ),
      _tint(0.35, 0.9),
    );
    canvas.drawRect(
      const Rect.fromLTWH(36, 48, 28, 12),
      Paint()..color = Colors.white.withValues(alpha: 0.14),
    );
    for (var i = 0; i < 3; i++) {
      canvas.drawLine(
        Offset(40, 52.0 + i * 4),
        Offset(60, 52.0 + i * 4),
        _line(1, 0.25),
      );
    }
  }

  void _wearable(Canvas canvas) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(42, 18, 16, 64),
        const Radius.circular(7),
      ),
      Paint()..color = const Color(0xFF11161F),
    );
    final face = RRect.fromRectAndRadius(
      const Rect.fromLTWH(31, 36, 38, 30),
      const Radius.circular(9),
    );
    canvas.drawRRect(face, _body);
    canvas.drawRRect(face, _line(1.2, 0.3));
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(35, 40, 30, 22),
        const Radius.circular(6),
      ),
      Paint()..color = const Color(0xFF060A11),
    );
    final pulse = Path()
      ..moveTo(37, 51)
      ..lineTo(43, 51)
      ..lineTo(46, 44)
      ..lineTo(50, 58)
      ..lineTo(54, 48)
      ..lineTo(57, 51)
      ..lineTo(63, 51);
    canvas.drawPath(pulse, _line(1.6, 0.9)..color = accent);
  }

  void _avatar(Canvas canvas) {
    // Busta běžce — hlava, ramena, náznak trupu.
    canvas.drawCircle(const Offset(50, 32), 12, _body);
    final torso = Path()
      ..moveTo(30, 78)
      ..cubicTo(30, 56, 40, 46, 50, 46)
      ..cubicTo(60, 46, 70, 56, 70, 78)
      ..close();
    canvas.drawPath(torso, _body);
    canvas.drawPath(torso, _line(1.3, 0.28));
    canvas.drawArc(
      const Rect.fromLTWH(38, 20, 24, 22),
      math.pi,
      math.pi,
      false,
      _line(1.6, 0.5),
    );
    canvas.drawLine(
      const Offset(50, 50),
      const Offset(50, 74),
      _line(1.2, 0.22),
    );
  }

  void _hurdle(Canvas canvas) {
    canvas.drawRect(const Rect.fromLTWH(20, 24, 60, 9), _body);
    canvas.drawRect(const Rect.fromLTWH(20, 24, 60, 9), _line(1.2, 0.3));
    canvas.drawRect(
      const Rect.fromLTWH(24, 33, 5, 42),
      Paint()..color = const Color(0xFF11161F),
    );
    canvas.drawRect(
      const Rect.fromLTWH(71, 33, 5, 42),
      Paint()..color = const Color(0xFF11161F),
    );
    canvas.drawRect(const Rect.fromLTWH(14, 72, 26, 6), _tint(0.1, 0.85));
    canvas.drawRect(const Rect.fromLTWH(60, 72, 26, 6), _tint(0.1, 0.85));
    canvas.drawLine(
      const Offset(29, 46),
      const Offset(71, 46),
      _line(1.4, 0.28),
    );
  }

  void _javelin(Canvas canvas) {
    canvas.save();
    canvas.translate(50, 50);
    canvas.rotate(-math.pi / 5);
    canvas.translate(-50, -50);
    canvas.drawRect(const Rect.fromLTWH(16, 48, 68, 4), _body);
    canvas.drawPath(
      Path()
        ..moveTo(84, 44)
        ..lineTo(94, 50)
        ..lineTo(84, 56)
        ..close(),
      _tint(0.5),
    );
    canvas.drawRect(const Rect.fromLTWH(40, 46, 14, 8), _tint(0.0, 0.9));
    canvas.restore();
  }

  void _discus(Canvas canvas) {
    canvas.drawOval(const Rect.fromLTWH(20, 38, 60, 26), _body);
    canvas.drawOval(const Rect.fromLTWH(20, 38, 60, 26), _line(1.4, 0.35));
    canvas.drawOval(const Rect.fromLTWH(34, 45, 32, 12), _tint(0.35, 0.55));
    canvas.drawOval(
      const Rect.fromLTWH(24, 60, 52, 10),
      Paint()..color = Colors.black.withValues(alpha: 0.28),
    );
  }

  void _shot(Canvas canvas) {
    canvas.drawCircle(const Offset(50, 52), 24, _body);
    canvas.drawCircle(const Offset(42, 44), 7, _tint(0.6, 0.35));
    canvas.drawCircle(const Offset(50, 52), 24, _line(1.3, 0.28));
  }

  void _baton(Canvas canvas) {
    canvas.save();
    canvas.translate(50, 50);
    canvas.rotate(-math.pi / 6);
    canvas.translate(-50, -50);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(26, 44, 48, 13),
        const Radius.circular(6),
      ),
      _body,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(26, 44, 48, 13),
        const Radius.circular(6),
      ),
      _line(1.2, 0.3),
    );
    canvas.drawRect(const Rect.fromLTWH(44, 44, 5, 13), _tint(0.5, 0.6));
    canvas.restore();
  }

  void _pole(Canvas canvas) {
    final path = Path()
      ..moveTo(18, 82)
      ..quadraticBezierTo(50, 62, 82, 18);
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5
        ..strokeCap = StrokeCap.round
        ..shader = LinearGradient(
          colors: [
            Color.lerp(accent, Colors.white, 0.3)!,
            Color.lerp(accent, Colors.black, 0.35)!,
          ],
        ).createShader(const Rect.fromLTWH(0, 0, 100, 100)),
    );
    canvas.drawPath(path, _line(1.2, 0.22));
  }

  void _podium(Canvas canvas) {
    const blocks = [
      [20.0, 56.0, 22.0, 22.0],
      [42.0, 42.0, 22.0, 36.0],
      [64.0, 62.0, 22.0, 16.0],
    ];
    for (var i = 0; i < blocks.length; i++) {
      final b = blocks[i];
      final rect = Rect.fromLTWH(b[0], b[1], b[2], b[3]);
      canvas.drawRect(rect, i == 1 ? _body : _tint(-0.15, 0.85));
      canvas.drawRect(rect, _line(1.1, 0.25));
    }
    canvas.drawRect(
      const Rect.fromLTWH(18, 78, 70, 5),
      Paint()..color = const Color(0xFF11161F),
    );
  }

  void _drone(Canvas canvas) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(38, 42, 24, 16),
        const Radius.circular(6),
      ),
      _body,
    );
    for (final arm in const [
      [38.0, 42.0, 20.0, 30.0],
      [62.0, 42.0, 80.0, 30.0],
    ]) {
      canvas.drawLine(
        Offset(arm[0], arm[1]),
        Offset(arm[2], arm[3]),
        _line(2.4, 0.6),
      );
      canvas.drawOval(
        Rect.fromCenter(center: Offset(arm[2], arm[3]), width: 26, height: 6),
        _tint(0.4, 0.45),
      );
    }
    canvas.drawCircle(
      const Offset(50, 58),
      5,
      Paint()..color = const Color(0xFF060A11),
    );
    canvas.drawCircle(const Offset(50, 58), 2.4, Paint()..color = accent);
  }

  void _glasses(Canvas canvas) {
    final shield = Path()
      ..moveTo(16, 44)
      ..quadraticBezierTo(50, 32, 84, 44)
      ..lineTo(80, 62)
      ..quadraticBezierTo(62, 64, 54, 56)
      ..lineTo(46, 56)
      ..quadraticBezierTo(38, 64, 20, 62)
      ..close();
    canvas.drawPath(shield, _body);
    canvas.drawPath(shield, _line(1.5, 0.55));
    canvas.drawLine(
      const Offset(24, 44),
      const Offset(46, 40),
      _line(1.2, 0.65),
    );
  }

  void _medal(Canvas canvas) {
    final ribbonL = Path()
      ..moveTo(32, 18)
      ..lineTo(44, 18)
      ..lineTo(52, 52)
      ..lineTo(44, 52)
      ..close();
    final ribbonR = Path()
      ..moveTo(68, 18)
      ..lineTo(56, 18)
      ..lineTo(48, 52)
      ..lineTo(56, 52)
      ..close();
    canvas.drawPath(ribbonL, _tint(-0.15, 0.9));
    canvas.drawPath(ribbonR, _tint(0.10, 0.9));
    canvas.drawCircle(const Offset(50, 64), 17, _body);
    canvas.drawCircle(const Offset(50, 64), 12, _line(1.3, 0.45));
    canvas.drawCircle(const Offset(50, 64), 17, _line(1.4, 0.6));
  }

  void _chestPod(Canvas canvas) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(16, 46, 68, 9),
        const Radius.circular(4),
      ),
      _dark,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(34, 38, 32, 24),
        const Radius.circular(7),
      ),
      _body,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(34, 38, 32, 24),
        const Radius.circular(7),
      ),
      _line(1.2, 0.45),
    );
    canvas.drawCircle(const Offset(50, 50), 3.4, _tint(0.55));
  }

  void _cap(Canvas canvas) {
    final dome = Path()
      ..moveTo(22, 56)
      ..cubicTo(24, 30, 68, 28, 72, 56)
      ..close();
    canvas.drawPath(dome, _body);
    canvas.drawPath(dome, _line(1.3, 0.35));
    final brim = Path()
      ..moveTo(60, 55)
      ..quadraticBezierTo(82, 54, 90, 62)
      ..lineTo(52, 61)
      ..close();
    canvas.drawPath(brim, _tint(0.25, 0.92));
    canvas.drawPath(brim, _line(1.2, 0.45));
  }

  void _gloves(Canvas canvas) {
    for (final side in const [-1.0, 1.0]) {
      final cx = 50.0 + side * 16.0;
      final glove = Path()
        ..moveTo(cx - 10, 40)
        ..lineTo(cx + 10, 40)
        ..lineTo(cx + 8, 74)
        ..lineTo(cx - 8, 74)
        ..close();
      canvas.drawPath(glove, _body);
      canvas.drawPath(glove, _line(1.2, 0.35));
      canvas.drawRect(Rect.fromLTWH(cx - 8, 66, 16, 6), _tint(0.4, 0.55));
    }
  }

  void _gaiter(Canvas canvas) {
    final tube = Path()
      ..moveTo(32, 28)
      ..quadraticBezierTo(50, 34, 68, 28)
      ..lineTo(72, 74)
      ..quadraticBezierTo(50, 80, 28, 74)
      ..close();
    canvas.drawPath(tube, _body);
    canvas.drawPath(tube, _line(1.3, 0.35));
    canvas.drawLine(
      const Offset(33, 44),
      const Offset(67, 44),
      _line(1.1, 0.28),
    );
    canvas.drawLine(
      const Offset(31, 58),
      const Offset(69, 58),
      _line(1.1, 0.28),
    );
  }

  void _nasalStrip(Canvas canvas) {
    final butterfly = Path()
      ..moveTo(18, 40)
      ..quadraticBezierTo(34, 46, 50, 44)
      ..quadraticBezierTo(66, 46, 82, 40)
      ..lineTo(82, 60)
      ..quadraticBezierTo(66, 54, 50, 56)
      ..quadraticBezierTo(34, 54, 18, 60)
      ..close();
    canvas.drawPath(butterfly, _body);
    canvas.drawPath(butterfly, _line(1.4, 0.45));
    canvas.drawLine(
      const Offset(24, 50),
      const Offset(76, 50),
      _line(1.6, 0.65),
    );
  }

  void _headband(Canvas canvas) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(20, 40, 60, 20),
        const Radius.circular(8),
      ),
      _body,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(20, 40, 60, 20),
        const Radius.circular(8),
      ),
      _line(1.3, 0.4),
    );
    canvas.drawRect(const Rect.fromLTWH(26, 47, 48, 5), _tint(0.45, 0.45));
  }

  void _brace(Canvas canvas) {
    final cuff = Path()
      ..moveTo(34, 26)
      ..lineTo(66, 26)
      ..lineTo(62, 76)
      ..lineTo(38, 76)
      ..close();
    canvas.drawPath(cuff, _body);
    canvas.drawPath(cuff, _line(1.3, 0.38));
    canvas.drawRect(const Rect.fromLTWH(35, 36, 30, 6), _tint(0.45, 0.45));
    canvas.drawRect(const Rect.fromLTWH(37, 60, 26, 6), _tint(0.45, 0.45));
  }

  void _earpieces(Canvas canvas) {
    for (final side in const [-1.0, 1.0]) {
      final cx = 50.0 + side * 20.0;
      final hook = Path()
        ..moveTo(cx, 38)
        ..quadraticBezierTo(cx + side * 12, 34, cx + side * 10, 56)
        ..quadraticBezierTo(cx + side * 8, 70, cx, 66);
      canvas.drawPath(hook, _line(3.2, 0.85)..color = accent);
      canvas.drawCircle(Offset(cx, 54), 8.5, _body);
      canvas.drawCircle(Offset(cx, 54), 4.0, _tint(0.55));
      canvas.drawCircle(Offset(cx, 54), 8.5, _line(1.3, 0.45));
    }
  }

  void _armWarmer(Canvas canvas) {
    for (final side in const [-1.0, 1.0]) {
      final cx = 50.0 + side * 16.0;
      final tube = Path()
        ..moveTo(cx - 7, 18)
        ..lineTo(cx + 7, 18)
        ..lineTo(cx + 5, 82)
        ..lineTo(cx - 5, 82)
        ..close();
      canvas.drawPath(tube, _body);
      canvas.drawPath(tube, _line(1.3, 0.4));
      canvas.drawRect(Rect.fromLTWH(cx - 6.5, 22, 13, 4.5), _tint(0.45, 0.6));
      canvas.drawRect(Rect.fromLTWH(cx - 5.2, 72, 10.4, 4.0), _tint(0.35, 0.5));
    }
  }

  void _hydrationBelt(Canvas canvas) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(16, 44, 68, 12),
        const Radius.circular(5),
      ),
      _body,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(16, 44, 68, 12),
        const Radius.circular(5),
      ),
      _line(1.3, 0.4),
    );
    for (final cx in const [32.0, 62.0]) {
      final flask = RRect.fromRectAndRadius(
        Rect.fromLTWH(cx, 32, 10, 28),
        const Radius.circular(4),
      );
      canvas.drawRRect(flask, Paint()..color = const Color(0xFF38BDF8));
      canvas.drawRRect(flask, _line(1.2, 0.55));
      canvas.drawRect(Rect.fromLTWH(cx + 2.5, 28, 5, 4), _tint(0.4, 0.8));
    }
  }

  void _kinesioTape(Canvas canvas) {
    final stem = Path()
      ..moveTo(43, 20)
      ..lineTo(57, 20)
      ..lineTo(57, 46)
      ..lineTo(43, 46)
      ..close();
    canvas.drawPath(stem, _body);
    canvas.drawPath(stem, _line(1.2, 0.45));
    for (final side in const [-1.0, 1.0]) {
      final branch = Path()
        ..moveTo(50 + side * 2, 42)
        ..quadraticBezierTo(50 + side * 22, 56, 50 + side * 20, 82)
        ..lineTo(50 + side * 11, 82)
        ..quadraticBezierTo(50 + side * 12, 60, 50, 46)
        ..close();
      canvas.drawPath(branch, _body);
      canvas.drawPath(branch, _line(1.2, 0.45));
    }
  }

  void _gpsVest(Canvas canvas) {
    final harness = Path()
      ..moveTo(24, 24)
      ..lineTo(38, 24)
      ..lineTo(41, 48)
      ..lineTo(59, 48)
      ..lineTo(62, 24)
      ..lineTo(76, 24)
      ..lineTo(76, 68)
      ..lineTo(24, 68)
      ..close();
    canvas.drawPath(harness, _body);
    canvas.drawPath(harness, _line(1.3, 0.4));
    final pod = RRect.fromRectAndRadius(
      const Rect.fromLTWH(40, 38, 20, 28),
      const Radius.circular(5),
    );
    canvas.drawRRect(pod, _dark);
    canvas.drawRRect(pod, _line(1.2, 0.5));
    canvas.drawCircle(const Offset(50, 52), 4.0, _tint(0.55));
  }

  void _achillesStrap(Canvas canvas) {
    final heelCurve = Path()
      ..moveTo(22, 68)
      ..quadraticBezierTo(28, 34, 48, 30)
      ..lineTo(74, 34)
      ..quadraticBezierTo(64, 52, 66, 70)
      ..close();
    canvas.drawPath(heelCurve, _dark);
    final band = RRect.fromRectAndRadius(
      const Rect.fromLTWH(20, 44, 54, 16),
      const Radius.circular(6),
    );
    canvas.drawRRect(band, _body);
    canvas.drawRRect(band, _line(1.4, 0.5));
    canvas.drawRect(const Rect.fromLTWH(56, 46, 8, 12), _tint(0.55));
  }

  void _hipTags(Canvas canvas) {
    for (final dx in const [0.0, 28.0]) {
      final tag = RRect.fromRectAndRadius(
        Rect.fromLTWH(20 + dx, 24, 32, 48),
        const Radius.circular(4),
      );
      canvas.drawRRect(tag, Paint()..color = const Color(0xFFF8FAFC));
      canvas.drawRRect(tag, _line(1.4, 0.45));
      canvas.drawRect(Rect.fromLTWH(24 + dx, 30, 24, 6), _body);
      canvas.drawRect(Rect.fromLTWH(27 + dx, 42, 18, 22), _tint(0.32));
    }
  }

  void _wristSweatband(Canvas canvas) {
    for (final dx in const [0.0, 26.0]) {
      final band = RRect.fromRectAndRadius(
        Rect.fromLTWH(23 + dx, 36, 28, 28),
        const Radius.circular(6),
      );
      canvas.drawRRect(band, _body);
      canvas.drawRRect(band, _line(1.4, 0.5));
      canvas.drawRect(Rect.fromLTWH(25 + dx, 46, 24, 7), _tint(0.45));
    }
  }

  void _laurelCrown(Canvas canvas) {
    final arc = Path()
      ..moveTo(24, 62)
      ..cubicTo(16, 40, 26, 22, 48, 22)
      ..cubicTo(74, 22, 84, 40, 76, 62);
    canvas.drawPath(
      arc,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5.5
        ..strokeCap = StrokeCap.round
        ..color = accent,
    );
    for (final angle in const [-0.95, -0.55, 0.55, 0.95]) {
      final lx = 50 + math.sin(angle) * 26;
      final ly = 44 - math.cos(angle) * 22;
      canvas.drawCircle(Offset(lx, ly), 5.0, _body);
      canvas.drawCircle(Offset(lx, ly), 5.0, _line(1.1, 0.5));
    }
    canvas.drawCircle(const Offset(50, 22), 6.0, _tint(0.70));
  }

  void _proTape(Canvas canvas) {
    final cuff = RRect.fromRectAndRadius(
      const Rect.fromLTWH(28, 38, 44, 24),
      const Radius.circular(6),
    );
    canvas.drawRRect(cuff, _body);
    canvas.drawRRect(cuff, _line(1.4, 0.5));
    final thumbLoop = Path()
      ..moveTo(32, 38)
      ..lineTo(44, 24)
      ..lineTo(54, 28)
      ..lineTo(46, 38)
      ..close();
    canvas.drawPath(thumbLoop, _tint(0.55));
    canvas.drawPath(thumbLoop, _line(1.2, 0.5));
  }

  void _iceCollar(Canvas canvas) {
    final horseshoe = Path()
      ..moveTo(28, 66)
      ..cubicTo(18, 42, 30, 22, 50, 22)
      ..cubicTo(70, 22, 82, 42, 72, 66);
    canvas.drawPath(
      horseshoe,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 10.0
        ..strokeCap = StrokeCap.round
        ..color = _body.color,
    );
    for (final pt in const [Offset(32, 46), Offset(50, 26), Offset(68, 46)]) {
      canvas.drawCircle(pt, 5.2, _tint(0.75));
      canvas.drawCircle(pt, 5.2, _line(1.1, 0.5));
    }
  }

  void _shinGuard(Canvas canvas) {
    final shell = Path()
      ..moveTo(34, 18)
      ..lineTo(66, 18)
      ..quadraticBezierTo(68, 52, 60, 82)
      ..lineTo(40, 82)
      ..quadraticBezierTo(32, 52, 34, 18)
      ..close();
    canvas.drawPath(shell, _body);
    canvas.drawPath(shell, _line(1.5, 0.5));
    for (final sy in const [32.0, 52.0]) {
      canvas.drawRect(Rect.fromLTWH(38, sy, 24, 5), _tint(0.55));
    }
  }

  void _ankleChip(Canvas canvas) {
    final strap = RRect.fromRectAndRadius(
      const Rect.fromLTWH(20, 42, 60, 18),
      const Radius.circular(6),
    );
    canvas.drawRRect(strap, _body);
    canvas.drawRRect(strap, _line(1.4, 0.5));
    final pod = RRect.fromRectAndRadius(
      const Rect.fromLTWH(38, 34, 24, 34),
      const Radius.circular(5),
    );
    canvas.drawRRect(pod, _dark);
    canvas.drawRRect(pod, _line(1.3, 0.5));
    canvas.drawCircle(const Offset(50, 51), 4.5, _tint(0.70));
  }

  void _bicepBand(Canvas canvas) {
    for (final dx in const [0.0, 30.0]) {
      final band = RRect.fromRectAndRadius(
        Rect.fromLTWH(21 + dx, 37, 28, 26),
        const Radius.circular(6),
      );
      canvas.drawRRect(band, _body);
      canvas.drawRRect(band, _line(1.4, 0.5));
      canvas.drawRect(Rect.fromLTWH(23 + dx, 46, 24, 6), _tint(0.55));
    }
  }

  void _powerBelt(Canvas canvas) {
    final belt = RRect.fromRectAndRadius(
      const Rect.fromLTWH(16, 38, 68, 24),
      const Radius.circular(6),
    );
    canvas.drawRRect(belt, _body);
    canvas.drawRRect(belt, _line(1.5, 0.5));
    final buckle = RRect.fromRectAndRadius(
      const Rect.fromLTWH(40, 34, 20, 32),
      const Radius.circular(4),
    );
    canvas.drawRRect(buckle, _dark);
    canvas.drawRRect(buckle, _line(1.4, 0.6));
    canvas.drawRect(const Rect.fromLTWH(44, 44, 12, 12), _tint(0.65));
  }

  void _forearmGuard(Canvas canvas) {
    for (final dx in const [0.0, 28.0]) {
      final guard = RRect.fromRectAndRadius(
        Rect.fromLTWH(24 + dx, 24, 24, 52),
        const Radius.circular(7),
      );
      canvas.drawRRect(guard, _body);
      canvas.drawRRect(guard, _line(1.4, 0.5));
      canvas.drawRect(Rect.fromLTWH(27 + dx, 36, 18, 22), _tint(0.55));
    }
  }

  void _coolingVest(Canvas canvas) {
    final vest = Path()
      ..moveTo(26, 22)
      ..lineTo(39, 22)
      ..quadraticBezierTo(50, 32, 61, 22)
      ..lineTo(74, 22)
      ..lineTo(78, 78)
      ..lineTo(22, 78)
      ..close();
    canvas.drawPath(vest, _body);
    canvas.drawPath(vest, _line(1.5, 0.5));
    for (final r in const [
      Rect.fromLTWH(31, 36, 15, 16),
      Rect.fromLTWH(54, 36, 15, 16),
      Rect.fromLTWH(31, 56, 15, 14),
      Rect.fromLTWH(54, 56, 15, 14),
    ]) {
      final pack = RRect.fromRectAndRadius(r, const Radius.circular(3));
      canvas.drawRRect(pack, _tint(0.65));
      canvas.drawRRect(pack, _line(1.0, 0.45));
    }
  }

  void _shoulderBrace(Canvas canvas) {
    for (final dx in const [0.0, 32.0]) {
      final cap = RRect.fromRectAndRadius(
        Rect.fromLTWH(20 + dx, 24, 28, 36),
        const Radius.circular(10),
      );
      canvas.drawRRect(cap, _body);
      canvas.drawRRect(cap, _line(1.4, 0.5));
    }
    canvas.drawRect(const Rect.fromLTWH(34, 48, 32, 9), _tint(0.65));
    canvas.drawRect(const Rect.fromLTWH(34, 48, 32, 9), _line(1.1, 0.5));
  }

  void _oxygenMask(Canvas canvas) {
    final cup = Path()
      ..moveTo(30, 36)
      ..quadraticBezierTo(50, 24, 70, 36)
      ..lineTo(66, 70)
      ..quadraticBezierTo(50, 82, 34, 70)
      ..close();
    canvas.drawPath(cup, _body);
    canvas.drawPath(cup, _line(1.5, 0.5));
    for (final pt in const [Offset(37, 54), Offset(63, 54)]) {
      canvas.drawCircle(pt, 6.5, _tint(0.70));
      canvas.drawCircle(pt, 6.5, _line(1.1, 0.5));
    }
    canvas.drawCircle(const Offset(50, 58), 5.0, _dark);
  }

  void _quadStrap(Canvas canvas) {
    for (final dx in const [0.0, 28.0]) {
      final band = RRect.fromRectAndRadius(
        Rect.fromLTWH(23 + dx, 36, 26, 28),
        const Radius.circular(6),
      );
      canvas.drawRRect(band, _body);
      canvas.drawRRect(band, _line(1.4, 0.5));
      canvas.drawRect(Rect.fromLTWH(26 + dx, 46, 20, 6), _tint(0.60));
    }
  }

  void _coolingShawl(Canvas canvas) {
    final shawl = Path()
      ..moveTo(22, 34)
      ..quadraticBezierTo(50, 22, 78, 34)
      ..lineTo(74, 68)
      ..lineTo(58, 68)
      ..quadraticBezierTo(50, 44, 42, 68)
      ..lineTo(26, 68)
      ..close();
    canvas.drawPath(shawl, _body);
    canvas.drawPath(shawl, _line(1.5, 0.5));
    for (final pt in const [Offset(34, 52), Offset(66, 52)]) {
      canvas.drawCircle(pt, 4.5, _tint(0.72));
    }
  }

  void _hamstringBand(Canvas canvas) {
    for (final dx in const [0.0, 28.0]) {
      final band = RRect.fromRectAndRadius(
        Rect.fromLTWH(23 + dx, 34, 26, 30),
        const Radius.circular(6),
      );
      canvas.drawRRect(band, _body);
      canvas.drawRRect(band, _line(1.4, 0.5));
      canvas.drawRect(Rect.fromLTWH(26 + dx, 41, 20, 4.5), _tint(0.65));
      canvas.drawRect(Rect.fromLTWH(26 + dx, 51, 20, 4.5), _tint(0.50));
    }
  }

  void _championshipSash(Canvas canvas) {
    final sash = Path()
      ..moveTo(26, 22)
      ..lineTo(40, 22)
      ..lineTo(74, 78)
      ..lineTo(60, 78)
      ..close();
    canvas.drawPath(sash, _body);
    canvas.drawPath(sash, _line(1.5, 0.5));
    final stripe = Path()
      ..moveTo(31, 22)
      ..lineTo(35, 22)
      ..lineTo(69, 78)
      ..lineTo(65, 78)
      ..close();
    canvas.drawPath(stripe, _tint(0.78));
  }

  void _clavicleTape(Canvas canvas) {
    for (final side in const [-1.0, 1.0]) {
      final path = Path()
        ..moveTo(50.0 + side * 6, 48)
        ..quadraticBezierTo(50.0 + side * 20, 36, 50.0 + side * 32, 46)
        ..lineTo(50.0 + side * 29, 55)
        ..quadraticBezierTo(50.0 + side * 18, 46, 50.0 + side * 6, 56)
        ..close();
      canvas.drawPath(path, _body);
      canvas.drawPath(path, _line(1.4, 0.5));
    }
    canvas.drawCircle(const Offset(50, 52), 4.0, _tint(0.68));
  }

  void _aeroHood(Canvas canvas) {
    final hood = Path()
      ..moveTo(30, 74)
      ..lineTo(28, 42)
      ..quadraticBezierTo(50, 14, 72, 42)
      ..lineTo(70, 74)
      ..lineTo(58, 74)
      ..lineTo(58, 48)
      ..quadraticBezierTo(50, 38, 42, 48)
      ..lineTo(42, 74)
      ..close();
    canvas.drawPath(hood, _body);
    canvas.drawPath(hood, _line(1.5, 0.5));
    canvas.drawLine(const Offset(50, 22), const Offset(50, 36), _tint(0.75));
  }

  void _lumbarTape(Canvas canvas) {
    for (final side in const [-1.0, 1.0]) {
      final strip = RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(50.0 + side * 12.0, 50.0),
          width: 12.0,
          height: 40.0,
        ),
        const Radius.circular(4.0),
      );
      canvas.drawRRect(strip, _body);
      canvas.drawRRect(strip, _line(1.4, 0.5));
      canvas.drawLine(
        Offset(50.0 + side * 12.0, 34),
        Offset(50.0 + side * 12.0, 66),
        _tint(0.68),
      );
    }
  }

  void _aerogelVest(Canvas canvas) {
    final vest = Path()
      ..moveTo(30, 28)
      ..lineTo(42, 28)
      ..lineTo(50, 36)
      ..lineTo(58, 28)
      ..lineTo(70, 28)
      ..lineTo(74, 58)
      ..lineTo(66, 62)
      ..lineTo(34, 62)
      ..lineTo(26, 58)
      ..close();
    canvas.drawPath(vest, _body);
    canvas.drawPath(vest, _line(1.5, 0.5));
    canvas.drawRect(const Rect.fromLTWH(38, 42, 24, 10), _tint(0.70));
  }

  void _patellaBand(Canvas canvas) {
    for (final dx in const [0.0, 28.0]) {
      final band = RRect.fromRectAndRadius(
        Rect.fromLTWH(22 + dx, 40, 28, 18),
        const Radius.circular(6),
      );
      canvas.drawRRect(band, _body);
      canvas.drawRRect(band, _line(1.4, 0.5));
      canvas.drawCircle(Offset(36 + dx, 49), 4.0, _tint(0.70));
    }
  }

  void _hydrationVest(Canvas canvas) {
    final vest = Path()
      ..moveTo(28, 24)
      ..lineTo(41, 24)
      ..lineTo(50, 34)
      ..lineTo(59, 24)
      ..lineTo(72, 24)
      ..lineTo(76, 70)
      ..lineTo(64, 70)
      ..lineTo(56, 52)
      ..lineTo(44, 52)
      ..lineTo(36, 70)
      ..lineTo(24, 70)
      ..close();
    canvas.drawPath(vest, _body);
    canvas.drawPath(vest, _line(1.5, 0.5));
    for (final cx in const [32.0, 62.0]) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(cx, 38, 6, 18),
          const Radius.circular(2.5),
        ),
        _tint(0.68),
      );
    }
  }

  @override
  bool shouldRepaint(_ItemArtPainter old) =>
      old.kind != kind ||
      old.accent != accent ||
      old.rarity != rarity ||
      old.sheenAnimation != sheenAnimation ||
      old._staticSheen != _staticSheen ||
      old.dimmed != dimmed;
}
