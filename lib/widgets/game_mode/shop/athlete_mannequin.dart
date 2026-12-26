import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../models/equipment_catalog.dart';

/// Figurína atleta oblečená do toho, co má hráč právě nasazené.
///
/// Barvy bere z katalogu šatníku (`colorHex`), takže náhled odpovídá tomu,
/// co uvidí v Unity na dráze. Když se prohlíží konkrétní kus, [preview] ho
/// na figuríně dočasně vymění a zvýrazní — zkouška před nákupem.
class AthleteMannequin extends StatelessWidget {
  const AthleteMannequin({
    super.key,
    required this.equippedIds,
    this.preview,
    this.highlightPhase = 0,
    this.pulse,
  });

  final Set<String> equippedIds;
  final EquipItem? preview;

  /// 0–1 fáze pulzu zvýrazněného slotu.
  final double highlightPhase;

  /// Sdílená animace pulzu. Předává se paintéru jako `repaint`, takže se
  /// překresluje jen plátno — figurína se kvůli animaci nepřestavuje.
  final Animation<double>? pulse;

  Map<String, EquipItem> get _slots {
    final slots = <String, EquipItem>{};
    for (final id in equippedIds) {
      final item = kEquipmentById[id];
      if (item == null || !kWardrobeSlots.contains(item.category)) continue;
      slots[item.category] = item;
    }
    final tried = preview;
    if (tried != null && kWardrobeSlots.contains(tried.category)) {
      slots[tried.category] = tried;
    }
    return slots;
  }

  @override
  Widget build(BuildContext context) {
    // LimitedBox se uplatní jen v neomezeném prostoru (list, sloupec bez
    // výšky) — jinde figurína vyplní, co dostane.
    return LimitedBox(
      maxWidth: 120,
      maxHeight: 200,
      child: ExcludeSemantics(
        child: RepaintBoundary(
          child: CustomPaint(
            size: Size.infinite,
            willChange: pulse != null,
            painter: _MannequinPainter(
              slots: _slots,
              highlightSlot:
                  preview != null && kWardrobeSlots.contains(preview!.category)
                  ? preview!.category
                  : null,
              highlightPhase: highlightPhase,
              pulse: pulse,
            ),
          ),
        ),
      ),
    );
  }
}

class _MannequinPainter extends CustomPainter {
  _MannequinPainter({
    required this.slots,
    required this.highlightSlot,
    required double highlightPhase,
    required this.pulse,
  }) : _staticPhase = highlightPhase,
       super(repaint: pulse);

  final Map<String, EquipItem> slots;
  final String? highlightSlot;
  final Animation<double>? pulse;
  final double _staticPhase;

  double get highlightPhase => pulse?.value ?? _staticPhase;

  static const Color _skin = Color(0xFF6E7C93);
  static const Color _skinShade = Color(0xFF4A5568);
  static const Color _bare = Color(0xFF2B3446);

  Color _colourOf(String slot, Color fallback) =>
      slots[slot]?.accent ?? fallback;

  @override
  void paint(Canvas canvas, Size size) {
    // Figurína se kreslí v prostoru 100 × 210 a škáluje na dostupnou plochu.
    final scale = math.min(size.width / 100, size.height / 210);
    final breath = math.sin(highlightPhase * math.pi * 2);
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(scale);
    canvas.translate(-50, -105);

    _stage(canvas, breath);
    _legs(canvas);
    _socksAndShoes(canvas);
    _shorts(canvas);

    canvas.save();
    canvas.translate(0, -breath * 0.75);
    _arms(canvas);
    _torso(canvas);
    _head(canvas);
    _singlet(canvas);
    _sleeve(canvas);
    _bib(canvas);
    canvas.restore();

    _highlight(canvas);

    canvas.restore();
  }

  void _stage(Canvas canvas, [double breath = 0.0]) {
    final floor = Rect.fromCenter(
      center: const Offset(50, 200),
      width: 84 + breath * 3.0,
      height: 20,
    );
    canvas.drawOval(
      floor,
      Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFF00D1FA).withValues(alpha: 0.25 + 0.05 * breath),
            Colors.transparent,
          ],
        ).createShader(floor),
    );
  }

  Paint _fill(Color colour) => Paint()
    ..shader = LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [
        Color.lerp(colour, Colors.white, 0.18)!,
        Color.lerp(colour, Colors.black, 0.38)!,
      ],
    ).createShader(const Rect.fromLTWH(0, 0, 100, 210));

  Paint get _edge => Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.1
    ..color = Colors.black.withValues(alpha: 0.35);

  void _head(Canvas canvas) {
    canvas.drawCircle(const Offset(50, 27), 13, _fill(_skin));
    canvas.drawCircle(const Offset(50, 27), 13, _edge);
    // Náznak vlasů / čelenky.
    canvas.drawArc(
      const Rect.fromLTWH(37, 14, 26, 26),
      math.pi * 1.05,
      math.pi * 0.9,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round
        ..color = _skinShade,
    );
    canvas.drawRect(const Rect.fromLTWH(45, 38, 10, 9), _fill(_skinShade));
  }

  void _torso(Canvas canvas) {
    final path = Path()
      ..moveTo(34, 48)
      ..lineTo(66, 48)
      ..lineTo(63, 82)
      ..lineTo(61, 106)
      ..lineTo(39, 106)
      ..lineTo(37, 82)
      ..close();
    canvas.drawPath(path, _fill(_bare));
    canvas.drawPath(path, _edge);
  }

  void _arms(Canvas canvas) {
    for (final side in const [-1, 1]) {
      final shoulderX = 50 + side * 16.0;
      final path = Path()
        ..moveTo(shoulderX, 48)
        ..lineTo(shoulderX + side * 7, 52)
        ..lineTo(shoulderX + side * 9, 104)
        ..lineTo(shoulderX + side * 2, 104)
        ..close();
      canvas.drawPath(path, _fill(_skin));
      canvas.drawPath(path, _edge);
      canvas.drawCircle(Offset(shoulderX + side * 5.5, 108), 4.5, _fill(_skin));
    }
  }

  void _legs(Canvas canvas) {
    for (final side in const [-1, 1]) {
      final hipX = 50 + side * 6.0;
      final path = Path()
        ..moveTo(hipX - side * 5, 100)
        ..lineTo(hipX + side * 11, 100)
        ..lineTo(hipX + side * 8, 150)
        ..lineTo(hipX + side * 6, 186)
        ..lineTo(hipX - side * 1, 186)
        ..lineTo(hipX - side * 2, 150)
        ..close();
      canvas.drawPath(path, _fill(_skin));
      canvas.drawPath(path, _edge);
    }
  }

  void _singlet(Canvas canvas) {
    final item = slots['Singlet'];
    final colour = _colourOf('Singlet', const Color(0xFF243044));
    final lowerName = item?.name.toLowerCase() ?? '';
    final isSuit = lowerName.contains('suit');
    final isCrop = lowerName.contains('crop');
    final bottom = isSuit ? 114.0 : (isCrop ? 84.0 : 100.0);
    final path = Path()
      ..moveTo(34, 47)
      ..lineTo(43, 52)
      ..lineTo(57, 52)
      ..lineTo(66, 47)
      ..lineTo(69, 56)
      ..lineTo(64, 62)
      ..lineTo(63, bottom)
      ..lineTo(37, bottom)
      ..lineTo(36, 62)
      ..lineTo(31, 56)
      ..close();
    canvas.drawPath(path, _fill(colour));
    canvas.drawPath(path, _edge);
    canvas.drawPath(
      Path()
        ..moveTo(43, 52)
        ..quadraticBezierTo(50, 60, 57, 52),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = Colors.white.withValues(alpha: 0.35),
    );
  }

  void _shorts(Canvas canvas) {
    final item = slots['Shorts'];
    final colour = _colourOf('Shorts', const Color(0xFF1B2333));
    final lowerName = item?.name.toLowerCase() ?? '';
    final isFullTight =
        lowerName.contains('tight') && !lowerName.contains('half');
    final isHalf = lowerName.contains('half');
    final isBrief = lowerName.contains('brief');
    final hemY = isFullTight
        ? 160.0
        : (isHalf ? 140.0 : (isBrief ? 120.0 : 132.0));
    final legW = isFullTight ? 10.0 : 13.0;
    final path = Path()
      ..moveTo(37, 98)
      ..lineTo(63, 98)
      ..lineTo(50 + legW + 3, hemY)
      ..lineTo(53, hemY)
      ..lineTo(50, 114)
      ..lineTo(47, hemY)
      ..lineTo(50 - legW - 3, hemY)
      ..close();
    canvas.drawPath(path, _fill(colour));
    canvas.drawPath(path, _edge);
    canvas.drawRect(
      const Rect.fromLTWH(37, 98, 26, 4),
      Paint()..color = Colors.white.withValues(alpha: 0.18),
    );
  }

  void _socksAndShoes(Canvas canvas) {
    final sockColour = _colourOf('Socks', const Color(0xFF39445C));
    final shoeColour = _colourOf('Shoes', const Color(0xFF2D3850));

    for (final side in const [-1, 1]) {
      final hipX = 50 + side * 6.0;
      final sock = Path()
        ..moveTo(hipX - side * 2, 158)
        ..lineTo(hipX + side * 8, 158)
        ..lineTo(hipX + side * 6, 186)
        ..lineTo(hipX - side * 1, 186)
        ..close();
      canvas.drawPath(sock, _fill(sockColour));
      canvas.drawPath(sock, _edge);

      final shoe = Path()
        ..moveTo(hipX - side * 2, 184)
        ..lineTo(hipX + side * 7, 184)
        ..lineTo(hipX + side * 13, 195)
        ..lineTo(hipX - side * 3, 195)
        ..close();
      canvas.drawPath(shoe, _fill(shoeColour));
      canvas.drawPath(shoe, _edge);
      canvas.drawLine(
        Offset(hipX - side * 3, 195),
        Offset(hipX + side * 13, 195),
        Paint()
          ..strokeWidth = 2
          ..color = Colors.black.withValues(alpha: 0.5),
      );
    }
  }

  void _drawArmSleeve(Canvas canvas, Color colour) {
    final path = Path()
      ..moveTo(66, 56)
      ..lineTo(73, 58)
      ..lineTo(75, 96)
      ..lineTo(68, 96)
      ..close();
    canvas.drawPath(path, _fill(colour));
    canvas.drawPath(path, _edge);
  }

  void _sleeve(Canvas canvas) {
    final item = slots['Sleeve'];
    if (item == null) return;
    final id = item.id;
    final lowerName = item.name.toLowerCase();
    if (id.startsWith('glasses_') || id.startsWith('visor_')) {
      final visor = RRect.fromRectAndRadius(
        const Rect.fromLTWH(39, 22, 22, 6.5),
        const Radius.circular(2.5),
      );
      canvas.drawRRect(visor, _fill(item.accent));
      canvas.drawRRect(visor, _edge);
      canvas.drawLine(
        const Offset(42, 24),
        const Offset(48, 24),
        Paint()
          ..strokeWidth = 1.0
          ..color = Colors.white.withValues(alpha: 0.65),
      );
      return;
    }
    if (id.startsWith('watch_')) {
      canvas.drawRect(const Rect.fromLTWH(25, 98, 7, 4.5), _fill(item.accent));
      canvas.drawCircle(
        const Offset(28.5, 100),
        3.4,
        Paint()..color = const Color(0xFF0A1018),
      );
      canvas.drawCircle(
        const Offset(28.5, 100),
        2.1,
        Paint()..color = item.accent,
      );
      _drawArmSleeve(canvas, item.accent);
      return;
    }
    if (id.startsWith('gloves_')) {
      for (final cx in const [28.5, 71.5]) {
        final hand = RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(cx, 107), width: 9, height: 10),
          const Radius.circular(3),
        );
        canvas.drawRRect(hand, _fill(item.accent));
        canvas.drawRRect(hand, _edge);
      }
      return;
    }
    if (id.startsWith('baton_')) {
      canvas.save();
      canvas.translate(28.5, 108);
      canvas.rotate(-0.45);
      final baton = RRect.fromRectAndRadius(
        const Rect.fromLTWH(-2.2, -10, 4.4, 20),
        const Radius.circular(2),
      );
      canvas.drawRRect(baton, _fill(item.accent));
      canvas.drawRRect(baton, _edge);
      canvas.restore();
      _drawArmSleeve(canvas, item.accent);
      return;
    }
    if (id.startsWith('thigh_')) {
      for (final x0 in const [35.0, 54.0]) {
        final thigh = Rect.fromLTWH(x0, 122, 11, 20);
        canvas.drawRect(thigh, _fill(item.accent));
        canvas.drawRect(thigh, _edge);
      }
      return;
    }
    if (id.startsWith('knee_')) {
      for (final x0 in const [36.0, 53.0]) {
        final strap = RRect.fromRectAndRadius(
          Rect.fromLTWH(x0, 146, 11, 6.5),
          const Radius.circular(2),
        );
        canvas.drawRRect(strap, _fill(item.accent));
        canvas.drawRRect(strap, _edge);
      }
      return;
    }
    if (id.startsWith('calf_') || lowerName.contains('calf')) {
      for (final x0 in const [37.0, 54.0]) {
        final calf = Rect.fromLTWH(x0, 155, 9, 19);
        canvas.drawRect(calf, _fill(item.accent));
        canvas.drawRect(calf, _edge);
      }
      return;
    }
    if (id.startsWith('ankle_')) {
      for (final x0 in const [37.0, 54.0]) {
        final brace = RRect.fromRectAndRadius(
          Rect.fromLTWH(x0, 174, 9, 10),
          const Radius.circular(2),
        );
        canvas.drawRRect(brace, _fill(item.accent));
        canvas.drawRRect(brace, _edge);
      }
      return;
    }
    if (id.startsWith('elbow_')) {
      for (final x0 in const [25.5, 67.0]) {
        final elbow = RRect.fromRectAndRadius(
          Rect.fromLTWH(x0, 73, 8, 14),
          const Radius.circular(2),
        );
        canvas.drawRRect(elbow, _fill(item.accent));
        canvas.drawRRect(elbow, _edge);
      }
      return;
    }
    if (id.startsWith('warmer_')) {
      for (final x0 in const [25.0, 67.5]) {
        final warmer = RRect.fromRectAndRadius(
          Rect.fromLTWH(x0, 56, 7.5, 42),
          const Radius.circular(2.5),
        );
        canvas.drawRRect(warmer, _fill(item.accent));
        canvas.drawRRect(warmer, _edge);
      }
      return;
    }
    if (id.startsWith('kinesio_')) {
      for (final side in const [-1.0, 1.0]) {
        final cx = 50.0 + side * 16.0;
        final tape = Path()
          ..moveTo(cx - side * 2, 46)
          ..lineTo(cx + side * 6, 52)
          ..lineTo(cx + side * 7, 74)
          ..lineTo(cx + side * 2, 74)
          ..close();
        canvas.drawPath(tape, _fill(item.accent));
        canvas.drawPath(tape, _edge);
      }
      return;
    }
    if (id.startsWith('achilles_')) {
      for (final side in const [-1.0, 1.0]) {
        final cx = 50.0 + side * 8.0;
        final strap = RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(cx, 179), width: 10.5, height: 7.5),
          const Radius.circular(2.5),
        );
        canvas.drawRRect(strap, _fill(item.accent));
        canvas.drawRRect(strap, _edge);
        canvas.drawLine(
          Offset(cx - 2.5, 176),
          Offset(cx - 2.5, 182),
          Paint()
            ..color = const Color(0xFFF8FAFC)
            ..strokeWidth = 1.1,
        );
      }
      return;
    }
    if (id.startsWith('sweatband_')) {
      for (final side in const [-1.0, 1.0]) {
        final band = RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(50.0 + side * 26.5, 98.0),
            width: 6.5,
            height: 6.0,
          ),
          const Radius.circular(2.0),
        );
        canvas.drawRRect(band, _fill(item.accent));
        canvas.drawRRect(band, _edge);
      }
      return;
    }
    if (id.startsWith('protape_')) {
      for (final side in const [-1.0, 1.0]) {
        final wrap = RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(50.0 + side * 26.8, 101.0),
            width: 7.5,
            height: 8.5,
          ),
          const Radius.circular(2.2),
        );
        canvas.drawRRect(wrap, _fill(item.accent));
        canvas.drawRRect(wrap, _edge);
      }
      return;
    }
    if (id.startsWith('shinguard_')) {
      for (final side in const [-1.0, 1.0]) {
        final cx = 50.0 + side * 7.8;
        final shell = RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(cx, 158.0), width: 6.8, height: 22.0),
          const Radius.circular(2.5),
        );
        canvas.drawRRect(shell, _fill(item.accent));
        canvas.drawRRect(shell, _edge);
      }
      return;
    }
    if (id.startsWith('bicepband_')) {
      for (final side in const [-1.0, 1.0]) {
        final band = RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(50.0 + side * 22.8, 60.0),
            width: 7.5,
            height: 6.5,
          ),
          const Radius.circular(2.2),
        );
        canvas.drawRRect(band, _fill(item.accent));
        canvas.drawRRect(band, _edge);
      }
      return;
    }
    if (id.startsWith('forearm_')) {
      for (final side in const [-1.0, 1.0]) {
        final guard = RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(50.0 + side * 26.2, 86.0),
            width: 7.2,
            height: 17.5,
          ),
          const Radius.circular(2.5),
        );
        canvas.drawRRect(guard, _fill(item.accent));
        canvas.drawRRect(guard, _edge);
      }
      return;
    }
    if (id.startsWith('shoulder_')) {
      for (final side in const [-1.0, 1.0]) {
        final cap = RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(50.0 + side * 20.5, 51.0),
            width: 12.0,
            height: 15.0,
          ),
          const Radius.circular(5.0),
        );
        canvas.drawRRect(cap, _fill(item.accent));
        canvas.drawRRect(cap, _edge);
      }
      canvas.drawRect(const Rect.fromLTWH(36, 52, 28, 4), _fill(item.accent));
      return;
    }
    if (id.startsWith('quadstrap_')) {
      for (final side in const [-1.0, 1.0]) {
        final strap = RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(50.0 + side * 8.5, 132.0),
            width: 12.0,
            height: 6.5,
          ),
          const Radius.circular(2.0),
        );
        canvas.drawRRect(strap, _fill(item.accent));
        canvas.drawRRect(strap, _edge);
      }
      return;
    }
    if (id.startsWith('hamband_')) {
      for (final side in const [-1.0, 1.0]) {
        final band = RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(50.0 + side * 8.5, 118.0),
            width: 12.5,
            height: 7.0,
          ),
          const Radius.circular(2.2),
        );
        canvas.drawRRect(band, _fill(item.accent));
        canvas.drawRRect(band, _edge);
      }
      return;
    }
    if (id.startsWith('clavtape_')) {
      for (final side in const [-1.0, 1.0]) {
        final strip = RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(50.0 + side * 12.5, 47.0),
            width: 11.0,
            height: 5.5,
          ),
          const Radius.circular(1.8),
        );
        canvas.drawRRect(strip, _fill(item.accent));
        canvas.drawRRect(strip, _edge);
      }
      return;
    }
    if (id.startsWith('lumbartape_')) {
      for (final side in const [-1.0, 1.0]) {
        final strip = RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(50.0 + side * 6.5, 85.0),
            width: 4.5,
            height: 14.0,
          ),
          const Radius.circular(1.5),
        );
        canvas.drawRRect(strip, _fill(item.accent));
        canvas.drawRRect(strip, _edge);
      }
      return;
    }
    if (id.startsWith('patella_')) {
      for (final side in const [-1.0, 1.0]) {
        final strap = RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(50.0 + side * 8.4, 150.5),
            width: 11.0,
            height: 5.5,
          ),
          const Radius.circular(2.0),
        );
        canvas.drawRRect(strap, _fill(item.accent));
        canvas.drawRRect(strap, _edge);
      }
      return;
    }
    _drawArmSleeve(canvas, item.accent);
  }

  void _bib(Canvas canvas) {
    final item = slots['Bib'];
    if (item == null) return;
    final id = item.id;
    if (id.startsWith('medal_')) {
      final rib = Path()
        ..moveTo(44, 46)
        ..lineTo(50, 68)
        ..lineTo(56, 46);
      canvas.drawPath(
        rib,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.6
          ..color = item.accent,
      );
      canvas.drawCircle(const Offset(50, 72), 6.2, _fill(item.accent));
      canvas.drawCircle(const Offset(50, 72), 6.2, _edge);
      return;
    }
    if (id.startsWith('pod_')) {
      canvas.drawRect(
        const Rect.fromLTWH(37, 70, 26, 4.5),
        Paint()..color = const Color(0xFF101520),
      );
      final pod = RRect.fromRectAndRadius(
        const Rect.fromLTWH(45, 68, 10, 8),
        const Radius.circular(2.5),
      );
      canvas.drawRRect(pod, _fill(item.accent));
      canvas.drawRRect(pod, _edge);
      return;
    }
    if (id.startsWith('cap_')) {
      final dome = Path()
        ..moveTo(37, 23)
        ..quadraticBezierTo(50, 8, 63, 23)
        ..close();
      canvas.drawPath(dome, _fill(item.accent));
      canvas.drawPath(dome, _edge);
      canvas.drawRect(const Rect.fromLTWH(42, 20, 22, 3.2), _fill(item.accent));
      return;
    }
    if (id.startsWith('gaiter_')) {
      final gaiter = RRect.fromRectAndRadius(
        const Rect.fromLTWH(43.5, 37, 13, 10.5),
        const Radius.circular(2.5),
      );
      canvas.drawRRect(gaiter, _fill(item.accent));
      canvas.drawRRect(gaiter, _edge);
      return;
    }
    if (id.startsWith('nasal_')) {
      final strip = RRect.fromRectAndRadius(
        const Rect.fromLTWH(46.5, 27, 7, 2.8),
        const Radius.circular(1),
      );
      canvas.drawRRect(strip, _fill(item.accent));
      canvas.drawRRect(strip, _edge);
      return;
    }
    if (id.startsWith('headband_')) {
      final band = RRect.fromRectAndRadius(
        const Rect.fromLTWH(37, 19, 26, 4.5),
        const Radius.circular(2),
      );
      canvas.drawRRect(band, _fill(item.accent));
      canvas.drawRRect(band, _edge);
      return;
    }
    if (id.startsWith('earpieces_')) {
      for (final cx in const [37.0, 63.0]) {
        canvas.drawCircle(Offset(cx, 26), 2.4, _fill(item.accent));
        canvas.drawCircle(Offset(cx, 26), 2.4, _edge);
      }
      return;
    }
    if (id.startsWith('belt_')) {
      final band = RRect.fromRectAndRadius(
        const Rect.fromLTWH(34, 88, 32, 6.0),
        const Radius.circular(2.0),
      );
      canvas.drawRRect(band, _fill(item.accent));
      canvas.drawRRect(band, _edge);
      for (final cx in const [40.0, 56.0]) {
        final flask = RRect.fromRectAndRadius(
          Rect.fromLTWH(cx, 85, 4.0, 10.0),
          const Radius.circular(1.5),
        );
        canvas.drawRRect(flask, Paint()..color = const Color(0xFF38BDF8));
        canvas.drawRRect(flask, _edge);
      }
      return;
    }
    if (id.startsWith('gps_')) {
      final harness = Path()
        ..moveTo(39, 49)
        ..lineTo(44, 49)
        ..lineTo(44, 62)
        ..lineTo(56, 62)
        ..lineTo(56, 49)
        ..lineTo(61, 49)
        ..lineTo(61, 66)
        ..lineTo(39, 66)
        ..close();
      canvas.drawPath(harness, _fill(item.accent));
      canvas.drawPath(harness, _edge);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(47, 52, 6, 9),
          const Radius.circular(2),
        ),
        Paint()..color = const Color(0xFF0A1018),
      );
      canvas.drawCircle(
        const Offset(50, 56.5),
        1.6,
        Paint()..color = item.accent,
      );
      return;
    }
    if (id.startsWith('hiptags_')) {
      for (final side in const [-1.0, 1.0]) {
        final cx = 50.0 + side * 15.5;
        final tag = RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(cx, 114), width: 9.0, height: 11.5),
          const Radius.circular(1.8),
        );
        canvas.drawRRect(tag, Paint()..color = const Color(0xFFF8FAFC));
        canvas.drawRRect(tag, _edge);
        canvas.drawRect(
          Rect.fromCenter(center: Offset(cx, 114), width: 5.5, height: 5.0),
          Paint()..color = item.accent,
        );
      }
      return;
    }
    if (id.startsWith('laurel_')) {
      final crown = Path()
        ..moveTo(41, 20)
        ..quadraticBezierTo(50, 11, 59, 20);
      canvas.drawPath(
        crown,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.8
          ..strokeCap = StrokeCap.round
          ..color = item.accent,
      );
      canvas.drawCircle(
        const Offset(50, 15.5),
        2.0,
        _fill(const Color(0xFFFEF3C7)),
      );
      return;
    }
    if (id.startsWith('icecollar_')) {
      final collar = Path()
        ..moveTo(43, 44)
        ..quadraticBezierTo(50, 50, 57, 44);
      canvas.drawPath(
        collar,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.2
          ..strokeCap = StrokeCap.round
          ..color = item.accent,
      );
      return;
    }
    if (id.startsWith('chip_')) {
      for (final side in const [-1.0, 1.0]) {
        final cx = 50.0 + side * 8.2;
        final pod = RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(cx, 180.0), width: 9.0, height: 6.0),
          const Radius.circular(2.0),
        );
        canvas.drawRRect(pod, _fill(item.accent));
        canvas.drawRRect(pod, _edge);
      }
      return;
    }
    if (id.startsWith('powerbelt_')) {
      final belt = RRect.fromRectAndRadius(
        const Rect.fromLTWH(34, 86, 32, 9.0),
        const Radius.circular(2.5),
      );
      canvas.drawRRect(belt, _fill(item.accent));
      canvas.drawRRect(belt, _edge);
      final buckle = RRect.fromRectAndRadius(
        const Rect.fromLTWH(46, 85, 8, 11.0),
        const Radius.circular(2.0),
      );
      canvas.drawRRect(buckle, Paint()..color = const Color(0xFFF8FAFC));
      canvas.drawRRect(buckle, _edge);
      return;
    }
    if (id.startsWith('coolvest_')) {
      final vest = RRect.fromRectAndRadius(
        const Rect.fromLTWH(37, 48, 26, 30),
        const Radius.circular(3.5),
      );
      canvas.drawRRect(vest, _fill(item.accent));
      canvas.drawRRect(vest, _edge);
      for (final cx in const [40.0, 52.0]) {
        canvas.drawRect(
          Rect.fromLTWH(cx, 53, 8, 9),
          Paint()..color = const Color(0xFFE0F2FE),
        );
      }
      return;
    }
    if (id.startsWith('oxymask_')) {
      final mask = RRect.fromRectAndRadius(
        const Rect.fromLTWH(44.5, 25.5, 11.0, 9.0),
        const Radius.circular(3.5),
      );
      canvas.drawRRect(mask, _fill(item.accent));
      canvas.drawRRect(mask, _edge);
      for (final cx in const [46.5, 53.5]) {
        canvas.drawCircle(
          Offset(cx, 30.0),
          1.8,
          Paint()..color = const Color(0xFFF8FAFC),
        );
      }
      return;
    }
    if (id.startsWith('shawl_')) {
      final shawl = Path()
        ..moveTo(33, 44)
        ..quadraticBezierTo(50, 39, 67, 44)
        ..lineTo(65, 62)
        ..lineTo(56, 62)
        ..quadraticBezierTo(50, 49, 44, 62)
        ..lineTo(35, 62)
        ..close();
      canvas.drawPath(shawl, _fill(item.accent));
      canvas.drawPath(shawl, _edge);
      return;
    }
    if (id.startsWith('sash_')) {
      final sash = Path()
        ..moveTo(35, 43)
        ..lineTo(42, 43)
        ..lineTo(65, 84)
        ..lineTo(58, 84)
        ..close();
      canvas.drawPath(sash, _fill(item.accent));
      canvas.drawPath(sash, _edge);
      return;
    }
    if (id.startsWith('hood_')) {
      final hood = Path()
        ..moveTo(38, 28)
        ..quadraticBezierTo(50, 9, 62, 28)
        ..lineTo(60, 42)
        ..lineTo(40, 42)
        ..close();
      canvas.drawPath(hood, _fill(item.accent));
      canvas.drawPath(hood, _edge);
      return;
    }
    if (id.startsWith('aerovest_')) {
      final vest = RRect.fromRectAndRadius(
        const Rect.fromLTWH(35, 44, 30, 24),
        const Radius.circular(4),
      );
      canvas.drawRRect(vest, _fill(item.accent));
      canvas.drawRRect(vest, _edge);
      return;
    }
    if (id.startsWith('hydrovest_')) {
      final vest = RRect.fromRectAndRadius(
        const Rect.fromLTWH(35, 45, 30, 28),
        const Radius.circular(4),
      );
      canvas.drawRRect(vest, _fill(item.accent));
      canvas.drawRRect(vest, _edge);
      for (final cx in const [38.0, 56.0]) {
        canvas.drawRect(
          Rect.fromLTWH(cx, 50, 6, 12),
          Paint()..color = const Color(0xFF38BDF8),
        );
      }
      return;
    }
    final rect = RRect.fromRectAndRadius(
      const Rect.fromLTWH(40, 66, 20, 16),
      const Radius.circular(2),
    );
    canvas.drawRRect(rect, Paint()..color = const Color(0xFFF6F6F2));
    canvas.drawRRect(rect, _edge);
    canvas.drawRect(
      const Rect.fromLTWH(43, 71, 14, 7),
      Paint()..color = const Color(0xFF11161F),
    );
  }

  Rect? _zoneForSlot(String slot) {
    switch (slot) {
      case 'Singlet':
        return const Rect.fromLTWH(28, 44, 44, 60);
      case 'Shorts':
        return const Rect.fromLTWH(31, 94, 38, 42);
      case 'Socks':
        return const Rect.fromLTWH(34, 154, 32, 34);
      case 'Shoes':
        return const Rect.fromLTWH(30, 180, 40, 20);
      case 'Sleeve':
        final sleeveItem = slots['Sleeve'];
        final id = sleeveItem?.id ?? '';
        final lowerName = sleeveItem?.name.toLowerCase() ?? '';
        if (id.startsWith('glasses_') || id.startsWith('visor_')) {
          return const Rect.fromLTWH(35, 18, 30, 14);
        }
        if (id.startsWith('gloves_')) {
          return const Rect.fromLTWH(20, 99, 60, 16);
        }
        if (id.startsWith('thigh_')) {
          return const Rect.fromLTWH(31, 118, 38, 28);
        }
        if (id.startsWith('knee_')) return const Rect.fromLTWH(32, 142, 36, 14);
        if (id.startsWith('calf_') || lowerName.contains('calf')) {
          return const Rect.fromLTWH(33, 152, 34, 24);
        }
        if (id.startsWith('ankle_')) {
          return const Rect.fromLTWH(33, 171, 34, 16);
        }
        if (id.startsWith('elbow_')) return const Rect.fromLTWH(20, 70, 60, 22);
        if (id.startsWith('warmer_')) {
          return const Rect.fromLTWH(21, 52, 58, 48);
        }
        if (id.startsWith('kinesio_')) {
          return const Rect.fromLTWH(24, 44, 52, 34);
        }
        if (id.startsWith('achilles_')) {
          return const Rect.fromLTWH(34, 173, 32, 13);
        }
        if (id.startsWith('sweatband_')) {
          return const Rect.fromLTWH(18, 92, 64, 13);
        }
        if (id.startsWith('protape_')) {
          return const Rect.fromLTWH(17, 94, 66, 15);
        }
        if (id.startsWith('shinguard_')) {
          return const Rect.fromLTWH(34, 144, 32, 28);
        }
        if (id.startsWith('bicepband_')) {
          return const Rect.fromLTWH(21, 53, 58, 16);
        }
        if (id.startsWith('forearm_')) {
          return const Rect.fromLTWH(18, 74, 64, 24);
        }
        if (id.startsWith('shoulder_')) {
          return const Rect.fromLTWH(22, 42, 56, 22);
        }
        if (id.startsWith('quadstrap_')) {
          return const Rect.fromLTWH(32, 124, 36, 16);
        }
        if (id.startsWith('hamband_')) {
          return const Rect.fromLTWH(32, 112, 36, 16);
        }
        if (id.startsWith('clavtape_')) {
          return const Rect.fromLTWH(28, 41, 44, 14);
        }
        if (id.startsWith('lumbartape_')) {
          return const Rect.fromLTWH(39, 77, 22, 16);
        }
        if (id.startsWith('patella_')) {
          return const Rect.fromLTWH(32, 146, 36, 12);
        }
        return const Rect.fromLTWH(63, 52, 16, 48);
      case 'Bib':
        final id = slots['Bib']?.id ?? '';
        if (id.startsWith('cap_')) return const Rect.fromLTWH(34, 10, 32, 16);
        if (id.startsWith('gaiter_')) {
          return const Rect.fromLTWH(40, 34, 20, 16);
        }
        if (id.startsWith('nasal_')) return const Rect.fromLTWH(43, 24, 14, 9);
        if (id.startsWith('headband_')) {
          return const Rect.fromLTWH(34, 16, 32, 10);
        }
        if (id.startsWith('earpieces_')) {
          return const Rect.fromLTWH(33, 20, 34, 14);
        }
        if (id.startsWith('belt_')) return const Rect.fromLTWH(31, 82, 38, 16);
        if (id.startsWith('gps_')) return const Rect.fromLTWH(35, 46, 30, 24);
        if (id.startsWith('hiptags_')) {
          return const Rect.fromLTWH(29, 106, 42, 16);
        }
        if (id.startsWith('laurel_')) {
          return const Rect.fromLTWH(37, 10, 26, 14);
        }
        if (id.startsWith('icecollar_')) {
          return const Rect.fromLTWH(39, 38, 22, 14);
        }
        if (id.startsWith('chip_')) return const Rect.fromLTWH(34, 174, 32, 13);
        if (id.startsWith('powerbelt_')) {
          return const Rect.fromLTWH(31, 82, 38, 17);
        }
        if (id.startsWith('coolvest_')) {
          return const Rect.fromLTWH(34, 45, 32, 36);
        }
        if (id.startsWith('oxymask_')) {
          return const Rect.fromLTWH(40, 22, 20, 16);
        }
        if (id.startsWith('shawl_')) return const Rect.fromLTWH(31, 39, 38, 25);
        if (id.startsWith('sash_')) return const Rect.fromLTWH(33, 41, 34, 46);
        if (id.startsWith('hood_')) return const Rect.fromLTWH(36, 9, 28, 34);
        if (id.startsWith('aerovest_')) {
          return const Rect.fromLTWH(34, 43, 32, 26);
        }
        if (id.startsWith('hydrovest_')) {
          return const Rect.fromLTWH(34, 44, 32, 30);
        }
        return const Rect.fromLTWH(37, 62, 26, 24);
      default:
        return null;
    }
  }

  /// Zvýraznění slotu, který se právě zkouší — obrys pulzuje.
  void _highlight(Canvas canvas) {
    final slot = highlightSlot;
    if (slot == null) return;
    final zone = _zoneForSlot(slot);
    if (zone == null) return;
    final pulse = 0.45 + 0.35 * math.sin(highlightPhase * math.pi * 2);
    canvas.drawRRect(
      RRect.fromRectAndRadius(zone.inflate(3), const Radius.circular(6)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = const Color(0xFF00D1FA).withValues(alpha: pulse),
    );
  }

  @override
  bool shouldRepaint(_MannequinPainter old) =>
      old.highlightSlot != highlightSlot ||
      old.pulse != pulse ||
      old._staticPhase != _staticPhase ||
      !_sameSlots(old.slots, slots);

  static bool _sameSlots(Map<String, EquipItem> a, Map<String, EquipItem> b) {
    if (a.length != b.length) return false;
    for (final entry in a.entries) {
      if (b[entry.key]?.id != entry.value.id) return false;
    }
    return true;
  }
}
