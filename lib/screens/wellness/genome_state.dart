import 'dart:math' as math;

import '../../models/game_mode_athlete.dart';
import '../../models/gene_locus.dart';
import '../../models/talent_projection.dart';

/// The athlete's genome and the rules for editing it, with no Flutter in it.
///
/// Mirrors [TalentTreeState] on the talent side: the screen keeps the
/// animations and the layout, the rules live here and can be tested directly.
class GenomeState {
  GenomeState({required this.athlete, List<GeneLocus>? loci})
    : loci = loci ?? GeneLocusData.all,
      rnaShards = athlete.rnaShards,
      glycogenCores = athlete.glycogenCores {
    for (final GeneLocus locus in this.loci) {
      levels[locus.id] = 1;
    }
    adoptAthleteLevels();
  }

  GameModeAthlete athlete;
  final List<GeneLocus> loci;

  /// Level per locus id, 1..maxLevel.
  final Map<String, int> levels = <String, int>{};

  int rnaShards;
  int glycogenCores;

  /// Unity payload key -> locus id.
  static const Map<String, String> payloadKeyToLocus = <String, String>{
    'actn3Level': 'actn3',
    'pparLevel': 'ppar',
    'mct1Level': 'mct1',
    'aceLevel': 'ace',
    'mstnLevel': 'mstn',
  };

  int levelOf(GeneLocus locus) => levels[locus.id] ?? 1;

  GeneLocus locusById(String id) =>
      loci.firstWhere((GeneLocus l) => l.id == id, orElse: () => loci.first);

  /// Pulls levels and resources off the athlete record.
  void adoptAthleteLevels() {
    rnaShards = athlete.rnaShards;
    glycogenCores = athlete.glycogenCores;
    levels[GeneLocusData.actn3.id] = athlete.actn3Level;
    levels[GeneLocusData.ppar.id] = athlete.pparLevel;
    levels[GeneLocusData.mct1.id] = athlete.mct1Level;
    levels[GeneLocusData.ace.id] = athlete.aceLevel;
    levels[GeneLocusData.mstn.id] = athlete.mstnLevel;
  }

  /// Applies a `genetic_profile` / `state_update` payload from the game runtime.
  ///
  /// Returns true when anything actually changed, so the screen can skip a
  /// rebuild for the many payloads that carry nothing for the lab.
  bool applyUnityPayload(Map<String, dynamic> payload) {
    bool changed = false;

    final Object? rna = payload['rnaShards'];
    if (rna is num && rna.toInt() != rnaShards) {
      rnaShards = rna.toInt();
      changed = true;
    }
    final Object? gly = payload['glycogenCores'];
    if (gly is num && gly.toInt() != glycogenCores) {
      glycogenCores = gly.toInt();
      changed = true;
    }

    payloadKeyToLocus.forEach((String key, String locusId) {
      final Object? value = payload[key];
      if (value is! num) return;
      final int level = value.toInt();
      if (levels[locusId] == level) return;
      levels[locusId] = level;
      changed = true;
    });

    if (changed) athlete = withGenome;
    return changed;
  }

  GameModeAthlete get withGenome => athlete.copyWith(
    rnaShards: rnaShards,
    glycogenCores: glycogenCores,
    actn3Level: levelOf(GeneLocusData.actn3),
    pparLevel: levelOf(GeneLocusData.ppar),
    mct1Level: levelOf(GeneLocusData.mct1),
    aceLevel: levelOf(GeneLocusData.ace),
    mstnLevel: levelOf(GeneLocusData.mstn),
  );

  // ── Splicing ──────────────────────────────────────────────────────────────
  bool canSplice(GeneLocus locus) =>
      !locus.isMaxed(levelOf(locus)) &&
      rnaShards >= locus.rnaCost &&
      glycogenCores >= locus.glycogenCost;

  /// Pays for and applies one level of [locus]. Returns the new level, or null
  /// when the mutation was not affordable.
  int? splice(GeneLocus locus) {
    if (!canSplice(locus)) return null;
    rnaShards -= locus.rnaCost;
    glycogenCores -= locus.glycogenCost;
    final int next = math.min(locus.maxLevel, levelOf(locus) + 1);
    levels[locus.id] = next;
    athlete = withGenome;
    return next;
  }

  // ── Projection ────────────────────────────────────────────────────────────
  /// Race projection with the genome's contribution folded into the athlete.
  TalentProjection projectionFor(Map<String, int> withLevels) {
    final Map<String, int> bonus = GeneLocusData.statBonusFor(withLevels);
    int stat(String key, int base) => (base + (bonus[key] ?? 0)).clamp(1, 99);
    return TalentProjection.from(
      speed: stat('speed', athlete.speed),
      power: stat('power', athlete.power),
      technique: stat('technique', athlete.technique),
      endurance: stat('endurance', athlete.endurance),
      reaction: stat('reaction', athlete.reaction),
      mental: stat('mental', athlete.mental),
    );
  }

  TalentProjection get projection => projectionFor(levels);

  /// Projection if [locus] were pushed one level further, or null when maxed.
  TalentProjection? previewFor(GeneLocus locus) {
    final int level = levelOf(locus);
    if (locus.isMaxed(level)) return null;
    return projectionFor(<String, int>{...levels, locus.id: level + 1});
  }

  /// Fraction of the whole genome that is expressed, 0..1.
  double get expression {
    final int total = loci.fold(0, (int sum, GeneLocus l) => sum + levelOf(l));
    final int max = loci.fold(0, (int sum, GeneLocus l) => sum + l.maxLevel);
    return max == 0 ? 0 : total / max;
  }
}
