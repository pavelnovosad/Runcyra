import 'czech_numbers.dart';

/// Czech plural forms for the counters that appear across the game screens.
///
/// Czech has three forms (1 / 2–4 / 5+), so string interpolation like
/// `'$count bodů'` produces broken text for exactly the counts players see most
/// often — `1 bodů`, `2 bodů`. Screen readers make it worse by reading it aloud.
String _plural(int count, String one, String few, String many) {
  if (count == 1) return '$count $one';
  if (count >= 2 && count <= 4) return '$count $few';
  return '$count $many';
}

/// `1 bod`, `3 body`, `9 bodů`
String pointsWord(int count) => _plural(count, 'bod', 'body', 'bodů');

/// `1 mince`, `3 mince`, `100 mincí`
String coinsWord(int count) => _plural(count, 'mince', 'mince', 'mincí');

/// `1 uzel`, `3 uzly`, `9 uzlů`
String nodesWord(int count) => _plural(count, 'uzel', 'uzly', 'uzlů');

/// `1 hodnost`, `3 hodnosti`, `9 hodností`
String ranksWord(int count) =>
    _plural(count, 'hodnost', 'hodnosti', 'hodností');

/// `1 gen`, `3 geny`, `9 genů`
String genesWord(int count) => _plural(count, 'gen', 'geny', 'genů');

/// `1 kus`, `3 kusy`, `9 kusů`
String piecesWord(int count) => _plural(count, 'kus', 'kusy', 'kusů');

/// Lokál pro „hledat v …": `v 1 kusu`, `ve 3 kusech`, `v 9 kusech`
String piecesLocative(int count) => _plural(count, 'kusu', 'kusech', 'kusech');

/// `1 den`, `3 dny`, `7 dní`
String daysWord(int count) => _plural(count, 'den', 'dny', 'dní');

/// `1 hodina`, `2 hodiny`, `5 hodin`
String hoursWord(int count) => _plural(count, 'hodina', 'hodiny', 'hodin');

/// `1 minuta`, `4 minuty`, `10 minut`
String minutesWord(int count) => _plural(count, 'minuta', 'minuty', 'minut');

/// `1 sekunda`, `3 sekundy`, `15 sekund`
String secondsWord(int count) => _plural(count, 'sekunda', 'sekundy', 'sekund');

/// `1 kilometr`, `3 kilometry`, `10 kilometrů`
String kilometersWord(int count) =>
    _plural(count, 'kilometr', 'kilometry', 'kilometrů');

/// `1 metr`, `4 metry`, `100 metrů`
String metersWord(int count) => _plural(count, 'metr', 'metry', 'metrů');

/// `1 aktivita`, `3 aktivity`, `8 aktivit`
String activitiesWord(int count) =>
    _plural(count, 'aktivita', 'aktivity', 'aktivit');

/// `1 kalorie`, `3 kalorie`, `500 kalorií`
String caloriesWord(int count) =>
    _plural(count, 'kalorie', 'kalorie', 'kalorií');

/// Jako [coinsWord], ale s oddělenými tisíci: `13 500 mincí`.
String coinsWordGrouped(int count) {
  final word = coinsWord(count).split(' ').last;
  return '${groupedNumber(count)} $word';
}
