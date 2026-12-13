import 'package:flutter_test/flutter_test.dart';

import 'package:athletics_app/localization/czech_numbers.dart';
import 'package:athletics_app/localization/czech_plurals.dart';

void main() {
  test('points use all three Czech plural forms', () {
    expect(pointsWord(0), '0 bodů');
    expect(pointsWord(1), '1 bod');
    expect(pointsWord(2), '2 body');
    expect(pointsWord(4), '4 body');
    expect(pointsWord(5), '5 bodů');
    expect(pointsWord(11), '11 bodů');
  });

  test('pieces decline correctly in both cases the shop needs', () {
    expect(piecesWord(1), '1 kus');
    expect(piecesWord(3), '3 kusy');
    expect(piecesWord(5), '5 kusů');
    expect(piecesWord(0), '0 kusů');

    expect(piecesLocative(1), '1 kusu');
    expect(piecesLocative(4), '4 kusech');
    expect(piecesLocative(41), '41 kusech');
  });

  test('thousands are grouped with a non-breaking space', () {
    expect(groupedNumber(999), '999');
    expect(groupedNumber(1000), '1\u00A0000');
    expect(groupedNumber(13500), '13\u00A0500');
    expect(groupedNumber(1234567), '1\u00A0234\u00A0567');
    expect(groupedNumber(0), '0');
    expect(groupedNumber(-2500), '−2\u00A0500');
  });

  test('coin counters group thousands and still decline', () {
    expect(coinsWordGrouped(1), '1 mince');
    expect(coinsWordGrouped(3), '3 mince');
    expect(coinsWordGrouped(13500), '13\u00A0500 mincí');
  });

  test('decimals use a comma and a typographic minus', () {
    expect(decimalNumber(2.25, 2), '2,25');
    expect(decimalNumber(-11, 0), '−11');
    expect(decimalNumber(-0.004, 2), '0,00');
    expect(decimalNumber(0, 1), '0,0');
  });

  test('coins, nodes, ranks and genes decline correctly', () {
    expect(coinsWord(1), '1 mince');
    expect(coinsWord(3), '3 mince');
    expect(coinsWord(100), '100 mincí');

    expect(nodesWord(1), '1 uzel');
    expect(nodesWord(3), '3 uzly');
    expect(nodesWord(9), '9 uzlů');

    expect(ranksWord(1), '1 hodnost');
    expect(ranksWord(2), '2 hodnosti');
    expect(ranksWord(7), '7 hodností');

    expect(genesWord(1), '1 gen');
    expect(genesWord(4), '4 geny');
    expect(genesWord(5), '5 genů');
  });

  test('sports, metrics and time units decline correctly', () {
    expect(daysWord(1), '1 den');
    expect(daysWord(3), '3 dny');
    expect(daysWord(7), '7 dní');

    expect(hoursWord(1), '1 hodina');
    expect(hoursWord(2), '2 hodiny');
    expect(hoursWord(5), '5 hodin');

    expect(minutesWord(1), '1 minuta');
    expect(minutesWord(4), '4 minuty');
    expect(minutesWord(10), '10 minut');

    expect(secondsWord(1), '1 sekunda');
    expect(secondsWord(3), '3 sekundy');
    expect(secondsWord(15), '15 sekund');

    expect(kilometersWord(1), '1 kilometr');
    expect(kilometersWord(3), '3 kilometry');
    expect(kilometersWord(10), '10 kilometrů');

    expect(metersWord(1), '1 metr');
    expect(metersWord(4), '4 metry');
    expect(metersWord(100), '100 metrů');

    expect(activitiesWord(1), '1 aktivita');
    expect(activitiesWord(3), '3 aktivity');
    expect(activitiesWord(8), '8 aktivit');

    expect(caloriesWord(1), '1 kalorie');
    expect(caloriesWord(3), '3 kalorie');
    expect(caloriesWord(500), '500 kalorií');
  });
}
