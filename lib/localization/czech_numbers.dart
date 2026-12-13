/// Formátování čísel podle českých zvyklostí.
///
/// Tisíce se oddělují mezerou (`13 500`), ne čárkou. Používá se pevná mezera,
/// aby se číslo nikdy nezlomilo na konci řádku.
library;

const String _thinSpace = ' ';

/// `1234567` → `1 234 567`
String groupedNumber(int value) {
  final negative = value < 0;
  final digits = value.abs().toString();
  final buffer = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buffer.write(_thinSpace);
    buffer.write(digits[i]);
  }
  return negative ? '−${buffer.toString()}' : buffer.toString();
}

/// `2.25` → `2,25` — desetinná čárka a typografické minus, ne spojovník.
String decimalNumber(double value, int decimals) {
  final text = value.abs().toStringAsFixed(decimals).replaceAll('.', ',');
  // `-0,0` po zaokrouhlení není záporné číslo, jen šum.
  final isNegative = value < 0 && double.parse(text.replaceAll(',', '.')) != 0;
  return isNegative ? '−$text' : text;
}
