import 'package:flutter_test/flutter_test.dart';

import 'package:athletics_app/models/game_mode_athlete.dart';
import 'package:athletics_app/models/gene_locus.dart';
import 'package:athletics_app/models/talent_projection.dart';
import 'package:athletics_app/screens/wellness/genome_state.dart';

GenomeState _genome({int rna = 20, int glycogen = 20}) => GenomeState(
  athlete: GameModeAthlete.defaultFor(
    'Tester',
  ).copyWith(rnaShards: rna, glycogenCores: glycogen),
);

void main() {
  group('Splicing', () {
    test('pays for a level and records it on the athlete', () {
      final GenomeState genome = _genome();
      const GeneLocus locus = GeneLocusData.actn3;
      final int rna = genome.rnaShards;
      final int gly = genome.glycogenCores;

      final int? level = genome.splice(locus);

      expect(level, 2);
      expect(genome.levelOf(locus), 2);
      expect(genome.rnaShards, rna - locus.rnaCost);
      expect(genome.glycogenCores, gly - locus.glycogenCost);
      expect(
        genome.athlete.actn3Level,
        2,
        reason: 'the athlete record must follow the genome',
      );
    });

    test('refuses without resources and changes nothing', () {
      final GenomeState genome = _genome(rna: 0, glycogen: 0);
      const GeneLocus locus = GeneLocusData.mct1;

      expect(genome.canSplice(locus), isFalse);
      expect(genome.splice(locus), isNull);
      expect(genome.levelOf(locus), 1);
    });

    test('refuses a maxed locus even with resources to burn', () {
      final GenomeState genome = _genome(rna: 999, glycogen: 999);
      const GeneLocus locus = GeneLocusData.mstn;

      while (genome.splice(locus) != null) {}

      expect(genome.levelOf(locus), locus.maxLevel);
      expect(genome.canSplice(locus), isFalse);
    });
  });

  group('Unity payloads', () {
    test('adopts resources and levels, and reports that it changed', () {
      final GenomeState genome = _genome();

      final bool changed = genome.applyUnityPayload(<String, dynamic>{
        'rnaShards': 7,
        'glycogenCores': 3,
        'actn3Level': 4,
      });

      expect(changed, isTrue);
      expect(genome.rnaShards, 7);
      expect(genome.glycogenCores, 3);
      expect(genome.levelOf(GeneLocusData.actn3), 4);
      expect(genome.athlete.rnaShards, 7);
    });

    test('reports no change for a payload that carries nothing new', () {
      final GenomeState genome = _genome(rna: 5, glycogen: 5);

      expect(
        genome.applyUnityPayload(<String, dynamic>{
          'rnaShards': 5,
          'glycogenCores': 5,
        }),
        isFalse,
        reason: 'an unchanged payload must not force a rebuild',
      );
      expect(
        genome.applyUnityPayload(<String, dynamic>{'coins': 100}),
        isFalse,
      );
    });

    test('ignores malformed values instead of crashing', () {
      final GenomeState genome = _genome(rna: 5);
      expect(
        genome.applyUnityPayload(<String, dynamic>{
          'rnaShards': 'lots',
          'actn3Level': null,
        }),
        isFalse,
      );
      expect(genome.rnaShards, 5);
    });
  });

  group('Projection', () {
    test('a stronger genome projects faster times', () {
      final GenomeState genome = _genome(rna: 999, glycogen: 999);
      final TalentProjection before = genome.projection;

      for (final GeneLocus locus in GeneLocusData.all) {
        while (genome.splice(locus) != null) {}
      }
      final TalentProjection after = genome.projection;

      expect(after.sprint100m, lessThan(before.sprint100m));
      expect(after.middle1500m, lessThan(before.middle1500m));
      expect(genome.expression, 1.0);
    });

    test('the preview shows the next level, and nothing when maxed', () {
      final GenomeState genome = _genome(rna: 999, glycogen: 999);
      const GeneLocus locus = GeneLocusData.actn3;

      final TalentProjection? preview = genome.previewFor(locus);
      expect(preview, isNotNull);
      expect(preview!.sprint100m, lessThan(genome.projection.sprint100m));

      while (genome.splice(locus) != null) {}
      expect(genome.previewFor(locus), isNull);
    });
  });
}
