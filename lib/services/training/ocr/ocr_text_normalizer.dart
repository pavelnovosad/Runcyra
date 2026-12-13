/// Offline OCR text normalizer that cleans up common optical character recognition
/// artifacts, diacritics issues, number/letter confusions, and formatting quirks
/// from whiteboard photos, coach notes, and scanned documents.
class OcrTextNormalizer {
  const OcrTextNormalizer._();

  /// Cleans and standardizes raw OCR text before passing to gym or running parsers.
  static String normalize(String rawText) {
    if (rawText.trim().isEmpty) return '';

    var text = rawText;

    // 1. Normalize line endings and whitespace
    text = text.replaceAll('\r\n', '\n').replaceAll('\r', '\n');

    // 2. Normalize non-standard quotation marks, dashes and full-width symbols
    text = text
        .replaceAll('–', '-') // en-dash
        .replaceAll('—', '-') // em-dash
        .replaceAll('−', '-') // minus sign
        .replaceAll('„', '"')
        .replaceAll('“', '"')
        .replaceAll('”', '"')
        .replaceAll('’', "'")
        .replaceAll('‘', "'")
        .replaceAll('`', "'")
        .replaceAll('：', ':') // full-width colon
        .replaceAll('；', ';')
        .replaceAll('，', ',')
        .replaceAll('·', ' ')
        .replaceAll('•', '-')
        .replaceAll('●', '-')
        .replaceAll('○', '-')
        .replaceAll('■', '-');

    // 3. Normalize multiplication signs (6x1000, 4x8)
    // Replace unicode multiplication signs (×, ✕, ✖) with ASCII 'x'
    text = text.replaceAll(RegExp(r'[×✕✖]'), 'x');

    // 4. Fix common OCR number-for-letter and letter-for-number confusions:
    // a) Pace formatting: e.g. "4.15/km" or "4.15 min/km" or "4:15/ km" -> "4:15/km"
    // Also "tempo 3.55" -> "tempo 3:55"
    text = text.replaceAllMapped(
      RegExp(
        r'(\b\d{1,2})\.([0-5]\d)\s*(?:\/|min\/|\/min)?\s*(km\b)',
        caseSensitive: false,
      ),
      (m) => '${m[1]}:${m[2]}/${m[3]}',
    );
    text = text.replaceAllMapped(
      RegExp(r'(?:temp[ou]|@)\s*(\d{1,2})\.([0-5]\d)\b', caseSensitive: false),
      (m) => 'tempo ${m[1]}:${m[2]}',
    );

    // b) 'O' or 'o' in place of zero '0' in distances / reps:
    // e.g. "1O km" -> "10 km", "2Okm" -> "20 km"
    text = text.replaceAllMapped(
      RegExp(r'\b(\d+)[Oo]\s*(km\b)', caseSensitive: false),
      (m) => '${m[1]}0 ${m[2]}',
    );
    // e.g. "1OOOm" -> "1000m", "5OOm" -> "500m", "4OOm" -> "400m"
    text = text.replaceAllMapped(
      RegExp(r'\b(\d+)[Oo]{2,3}\s*(m\b)', caseSensitive: false),
      (m) {
        final zeroes = '0' * (m[0]!.length - m[1]!.length - m[2]!.length);
        return '${m[1]}$zeroes${m[2]}';
      },
    );
    // e.g. "6x 1OOO" or "8x 4OO"
    text = text.replaceAllMapped(
      RegExp(r'(\d+\s*x\s*\d+)[Oo]{1,3}\b', caseSensitive: false),
      (m) => m[0]!.replaceAll(RegExp(r'[Oo]'), '0'),
    );

    // c) 'l' (lowercase L) or 'I' (uppercase i) or '|' in place of '1':
    // e.g. "l0 km" -> "10 km", "l5 km" -> "15 km", "l2 km" -> "12 km"
    text = text.replaceAllMapped(
      RegExp(r'\b[lI|]([0-9])\s*(km|m)\b', caseSensitive: false),
      (m) => '1${m[1]} ${m[2]}',
    );
    // e.g. "6x l000" -> "6x 1000", "5x l km" -> "5x 1 km"
    text = text.replaceAllMapped(
      RegExp(r'(\d+\s*x\s*)[lI|](\d{2,3}|(?:\s*km))\b', caseSensitive: false),
      (m) => '${m[1]}1${m[2]}',
    );

    // 5. Fix rest intervals written with colon:
    // e.g. "meziklus 1:30", "pauza 2:00" -> normalize spacing
    text = text.replaceAllMapped(
      RegExp(
        r'(meziklus|meziklusem|pauza|odpo[čc]inek|p\:)\s*(\d{1,2}):(\d{2})',
        caseSensitive: false,
      ),
      (m) {
        final mins = int.tryParse(m[2]!) ?? 1;
        final secs = int.tryParse(m[3]!) ?? 0;
        final totalSecs = mins * 60 + secs;
        return '${m[1]} ${totalSecs}s';
      },
    );

    // 6. Join broken lines where an interval statement was split across lines by OCR
    // e.g. line ending with '+' or ',' or 's' or 'meziklus'
    final lines = text.split('\n');
    final mergedLines = <String>[];
    for (int i = 0; i < lines.length; i++) {
      final line = lines[i].trim();
      if (line.isEmpty) continue;

      if (mergedLines.isNotEmpty) {
        final lastLine = mergedLines.last;
        final lastLower = lastLine.toLowerCase();
        if (lastLine.endsWith('+') ||
            lastLine.endsWith(',') ||
            lastLower.endsWith(' s') ||
            lastLower.endsWith(' a') ||
            lastLower.endsWith(' v tempu') ||
            lastLower.endsWith(' meziklus') ||
            lastLower.endsWith(' meziklusem') ||
            lastLower.endsWith(' pauza')) {
          mergedLines[mergedLines.length - 1] = '$lastLine $line';
          continue;
        }
      }
      mergedLines.add(line);
    }

    return mergedLines.join('\n');
  }
}
