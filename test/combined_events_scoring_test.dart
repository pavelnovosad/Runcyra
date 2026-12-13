import 'package:flutter_test/flutter_test.dart';
import 'package:athletics_app/services/athletics/combined_events_scoring_service.dart';

void main() {
  group('CombinedEventsScoringService - Official World Athletics Scoring', () {
    const service = CombinedEventsScoringService.instance;

    test('Men Decathlon 100m sprint scoring points accuracy', () {
      final disc = CombinedEventsScoringService.decathlon100m;
      // 10.42s -> 994 pts
      expect(disc.calculatePoints(10.42), equals(994));
      // 10.00s -> 1096 pts
      expect(disc.calculatePoints(10.00), equals(1096));
      // 11.00s -> 861 pts
      expect(disc.calculatePoints(11.00), equals(861));
    });

    test('Men Decathlon Long Jump scoring points accuracy', () {
      final disc = CombinedEventsScoringService.decathlonLongJump;
      // 7.64m -> 970 pts
      expect(disc.calculatePoints(7.64), equals(970));
      // 8.00m -> 1061 pts
      expect(disc.calculatePoints(8.00), equals(1061));
    });

    test('Men Decathlon Shot Put scoring points accuracy', () {
      final disc = CombinedEventsScoringService.decathlonShotPut;
      // 15.80m -> 839 pts
      expect(disc.calculatePoints(15.80), equals(839));
      // 16.00m -> 851 pts
      expect(disc.calculatePoints(16.00), equals(851));
    });

    test('Men Decathlon High Jump scoring points accuracy', () {
      final disc = CombinedEventsScoringService.decathlonHighJump;
      // 2.12m -> 915 pts
      expect(disc.calculatePoints(2.12), equals(915));
      // 2.00m -> 803 pts
      expect(disc.calculatePoints(2.00), equals(803));
    });

    test('Men Decathlon 400m dash scoring points accuracy', () {
      final disc = CombinedEventsScoringService.decathlon400m;
      // 46.80s -> 968 pts
      expect(disc.calculatePoints(46.80), equals(968));
      // 48.00s -> 909 pts
      expect(disc.calculatePoints(48.00), equals(909));
    });

    test('Men Decathlon 110m hurdles scoring points accuracy', () {
      final disc = CombinedEventsScoringService.decathlon110mHurdles;
      // 13.92s -> 985 pts
      expect(disc.calculatePoints(13.92), equals(985));
      // 14.50s -> 911 pts
      expect(disc.calculatePoints(14.50), equals(911));
    });

    test('Men Decathlon Discus throw scoring points accuracy', () {
      final disc = CombinedEventsScoringService.decathlonDiscusThrow;
      // 49.50m -> 860 pts
      expect(disc.calculatePoints(49.50), equals(860));
      // 45.00m -> 767 pts
      expect(disc.calculatePoints(45.00), equals(767));
    });

    test('Men Decathlon Pole Vault scoring points accuracy', () {
      final disc = CombinedEventsScoringService.decathlonPoleVault;
      // 5.30m -> 1004 pts
      expect(disc.calculatePoints(5.30), equals(1004));
      // 4.80m -> 849 pts
      expect(disc.calculatePoints(4.80), equals(849));
    });

    test('Men Decathlon Javelin throw scoring points accuracy', () {
      final disc = CombinedEventsScoringService.decathlonJavelinThrow;
      // 68.40m -> 865 pts
      expect(disc.calculatePoints(68.40), equals(865));
      // 60.00m -> 738 pts
      expect(disc.calculatePoints(60.00), equals(738));
    });

    test('Men Decathlon 1500m final scoring points accuracy', () {
      final disc = CombinedEventsScoringService.decathlon1500m;
      // 4:18.20 = 258.20s -> 824 pts
      expect(disc.calculatePoints(258.20), equals(824));
      // 4:30.00 = 270.00s -> 745 pts
      expect(disc.calculatePoints(270.00), equals(745));
    });

    test(
      'Full Decathlon scorecard evaluation computes 9000+ points mastery',
      () {
        final marks = {
          '100m': 10.42,
          'LJ': 7.64,
          'SP': 15.80,
          'HJ': 2.12,
          '400m': 46.80,
          '110H': 13.92,
          'DT': 49.50,
          'PV': 5.30,
          'JT': 68.40,
          '1500m': 258.20,
        };

        final report = service.evaluateScorecard(
          type: CombinedEventType.decathlon,
          marksByCode: marks,
        );

        expect(report.day1Points, equals(994 + 970 + 839 + 915 + 968)); // 4686
        expect(report.day2Points, equals(985 + 860 + 1004 + 865 + 824)); // 4538
        expect(report.totalPoints, equals(9224));
        expect(report.masterTier, contains('9000+'));
        expect(report.categoryPoints['track'], greaterThan(3500));
        expect(report.categoryPoints['jump'], greaterThan(2500));
        expect(report.categoryPoints['throw'], greaterThan(2400));
        expect(report.balanceDiagnosisCs, isNotEmpty);
      },
    );

    test(
      'Women Heptathlon scorecard evaluation computes points accurately',
      () {
        final marks = {
          '100H': 12.80,
          'HJ': 1.86,
          'SP': 15.20,
          '200m': 23.50,
          'LJ': 6.70,
          'JT': 50.00,
          '800m': 128.50, // 2:08.50
        };

        final report = service.evaluateScorecard(
          type: CombinedEventType.heptathlon,
          marksByCode: marks,
        );

        expect(report.day1Points, greaterThan(3500));
        expect(report.day2Points, greaterThan(2500));
        expect(report.totalPoints, greaterThan(6800));
        expect(report.masterTier.toLowerCase(), contains('medaile'));
      },
    );

    test('Inversely calculates required mark in final 1500m event', () {
      final marksBefore1500m = {
        '100m': 10.42,
        'LJ': 7.64,
        'SP': 15.80,
        'HJ': 2.12,
        '400m': 46.80,
        '110H': 13.92,
        'DT': 49.50,
        'PV': 5.30,
        'JT': 68.40,
        // 1500m not yet run
      };

      // Current points = 8400. To reach 9224, athlete needs 824 points in 1500m.
      final reqSeconds = service.calculateFinalEventRequirement(
        type: CombinedEventType.decathlon,
        marksByCode: marksBefore1500m,
        targetTotal: 9224,
      );

      expect(reqSeconds, isNotNull);
      // Expected around 258.2s (4:18.2)
      expect(reqSeconds!, closeTo(258.20, 0.5));
    });

    test(
      'Edge cases: zero, negative, or substandard marks cleanly return 0 points',
      () {
        final disc = CombinedEventsScoringService.decathlon100m;
        expect(disc.calculatePoints(0.0), equals(0));
        expect(disc.calculatePoints(-10.0), equals(0));
        expect(
          disc.calculatePoints(25.0),
          equals(0),
        ); // Worse than cut-off b (18.0s)

        final jump = CombinedEventsScoringService.decathlonLongJump;
        expect(jump.calculatePoints(0.5), equals(0)); // 50cm is below b (220cm)
      },
    );
  });
}
