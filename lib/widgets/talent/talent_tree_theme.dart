import 'package:flutter/material.dart';

import '../../models/talent_node.dart';

/// Visual identity of one talent branch.
///
/// Every branch owns a full palette instead of a single accent colour, so the
/// three trees read as three different biomes rather than a recoloured copy.
@immutable
class TalentPalette {
  const TalentPalette({
    required this.branch,
    required this.label,
    required this.shortLabel,
    required this.sigil,
    required this.core,
    required this.glow,
    required this.deep,
    required this.spark,
    required this.nebulaA,
    required this.nebulaB,
  });

  final TalentBranch branch;
  final String label;
  final String shortLabel;
  final String sigil;

  /// Primary line / border colour.
  final Color core;

  /// Bloom colour used for halos and shadows.
  final Color glow;

  /// Darkest surface tint of the branch.
  final Color deep;

  /// Hot accent used for pulses, sparks and the unlock burst.
  final Color spark;

  final Color nebulaA;
  final Color nebulaB;

  LinearGradient get railGradient => LinearGradient(
    colors: <Color>[core, spark],
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
  );

  LinearGradient get surfaceGradient => LinearGradient(
    colors: <Color>[deep.withValues(alpha: 0.92), deep.withValues(alpha: 0.62)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const TalentPalette speed = TalentPalette(
    branch: TalentBranch.speed,
    label: 'RYCHLOST & ODRAZ',
    shortLabel: 'RYCHLOST',
    sigil: '🔋',
    core: Color(0xFF38BDF8),
    glow: Color(0xFF22D3EE),
    deep: Color(0xFF06182B),
    spark: Color(0xFF7DD3FC),
    nebulaA: Color(0xFF0EA5E9),
    nebulaB: Color(0xFF1D4ED8),
  );

  static const TalentPalette endurance = TalentPalette(
    branch: TalentBranch.endurance,
    label: 'METABOLISMUS & KONDICE',
    shortLabel: 'KONDICE',
    sigil: '🧬',
    core: Color(0xFF10B981),
    glow: Color(0xFF34D399),
    deep: Color(0xFF03211A),
    spark: Color(0xFFA3E635),
    nebulaA: Color(0xFF059669),
    nebulaB: Color(0xFF0F766E),
  );

  static const TalentPalette mental = TalentPalette(
    branch: TalentBranch.mental,
    label: 'MENTÁLNÍ ODOLNOST',
    shortLabel: 'PSYCHIKA',
    sigil: '🧠',
    core: Color(0xFFA855F7),
    glow: Color(0xFFC084FC),
    deep: Color(0xFF17082B),
    spark: Color(0xFFF0ABFC),
    nebulaA: Color(0xFF7C3AED),
    nebulaB: Color(0xFFC026D3),
  );

  static const List<TalentPalette> all = <TalentPalette>[
    speed,
    endurance,
    mental,
  ];

  /// Builds a palette around an arbitrary accent — used by screens outside the
  /// talent tree that want to reuse its effects (the gene lab's splice burst).
  static TalentPalette fromAccent(Color accent, {String label = ''}) {
    final HSLColor hsl = HSLColor.fromColor(accent);
    return TalentPalette(
      branch: TalentBranch.speed,
      label: label,
      shortLabel: label,
      sigil: '',
      core: accent,
      glow: hsl.withLightness((hsl.lightness + 0.12).clamp(0.0, 1.0)).toColor(),
      deep: hsl.withLightness(0.07).withSaturation(0.55).toColor(),
      spark: hsl
          .withLightness((hsl.lightness + 0.24).clamp(0.0, 1.0))
          .toColor(),
      nebulaA: accent,
      nebulaB: hsl.withHue((hsl.hue + 28) % 360).toColor(),
    );
  }

  static TalentPalette of(TalentBranch branch) {
    switch (branch) {
      case TalentBranch.speed:
        return speed;
      case TalentBranch.endurance:
        return endurance;
      case TalentBranch.mental:
        return mental;
    }
  }
}

/// Layout + motion constants shared by every constellation widget.
class TalentTreeMetrics {
  TalentTreeMetrics._();

  /// Virtual canvas the constellation is authored in. The [InteractiveViewer]
  /// maps this onto the viewport, so all layout maths stays resolution free.
  static const Size canvas = Size(960, 1220);

  static const Size nodeCard = Size(186, 116);

  /// Below this scale the node cards collapse into glyph orbs (level of detail).
  static const double orbThreshold = 0.58;

  /// Scale that keeps node labels readable; the initial camera aims for this on
  /// phones and opens wider on tablets.
  static double readableScale(Size viewport) =>
      (viewport.width / 620).clamp(0.68, 1.10);

  static const double minScale = 0.30;
  static const double maxScale = 1.85;

  /// One shared ambient loop drives every painter so the screen breathes in sync.
  static const Duration ambientLoop = Duration(seconds: 6);
  static const Duration unlockBurst = Duration(milliseconds: 1400);
  static const Duration entrance = Duration(milliseconds: 900);
  static const Duration holdToUnlock = Duration(milliseconds: 620);
}

/// Colours for the six athlete stats, shared by the radar and the detail panel.
class TalentStatPalette {
  TalentStatPalette._();

  static const Map<String, Color> byKey = <String, Color>{
    'speed': Color(0xFF38BDF8),
    'power': Color(0xFFF43F5E),
    'technique': Color(0xFF10B981),
    'endurance': Color(0xFFF59E0B),
    'reaction': Color(0xFFA855F7),
    'mental': Color(0xFFEC4899),
  };

  static const Map<String, String> labelByKey = <String, String>{
    'speed': 'Rychlost',
    'power': 'Síla',
    'technique': 'Technika',
    'endurance': 'Vytrvalost',
    'reaction': 'Reakce',
    'mental': 'Psychika',
  };

  static Color color(String key) => byKey[key] ?? const Color(0xFF38BDF8);

  static String label(String key) => labelByKey[key.toLowerCase()] ?? key;
}
