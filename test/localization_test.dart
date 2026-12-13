import 'package:athletics_app/localization/app_strings.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Czech Localization Tests', () {
    final csStrings = AppStrings('cs');

    test('exact translation mappings', () {
      expect(csStrings.text('Today Brief'), 'Dnešní doporučení');
      expect(csStrings.text('CONFIDENCE: '), 'SPOLEHLIVOST: ');
      expect(csStrings.text('FRESHNESS: '), 'ČERSTVOST: ');
      expect(csStrings.text('LIVE'), 'AKTUÁLNÍ');
      expect(csStrings.text('Not closed yet'), 'Zatím nedokončeno');
      expect(csStrings.text('session done'), 'trénink dokončen');
      expect(csStrings.text('sessions done'), 'tréninky dokončené');
      expect(
        csStrings.text(
          'Failed to establish database connection with Runcyra backend.',
        ),
        'Nepodařilo se navázat spojení se serverem Runcyra.',
      );
      expect(
        csStrings.text('No active training priorities'),
        'Žádné aktivní priority tréninku',
      );
      expect(
        csStrings.text(
          'Priorities will appear here once the coach schedules activities.',
        ),
        'Priority se zobrazí, jakmile kouč naplánuje vaše aktivity.',
      );
      expect(csStrings.text('Fuel'), 'Výživa');
      expect(csStrings.text('Recovery'), 'Regenerace');
    });

    test('dynamic replacements for win conditions', () {
      expect(
        csStrings.text(
          'Win condition: finish the day more recovered than you started it.',
        ),
        'Dnes udělej tohle: Zaměř se na regeneraci a dokonči den odpočatější.',
      );
      expect(
        csStrings.text(
          'Win condition: complete the key session without stealing freshness from the next race signal.',
        ),
        'Dnes udělej tohle: Dokonči klíčový trénink, aniž bys obětoval čerstvost pro příští závod.',
      );
      expect(
        csStrings.text(
          'Win condition: log one meaningful session and keep enough energy to repeat tomorrow.',
        ),
        'Dnes udělej tohle: Odtrénuj jednu kvalitní lekci a ponech si dostatek energie na zítřek.',
      );
      expect(
        csStrings.text(
          'Win condition: back the work with cleaner fuel timing before the day ends.',
        ),
        'Dnes udělej tohle: Podpoř dnešní trénink správným načasováním jídla.',
      );
      expect(
        csStrings.text(
          'Win condition: convert today’s signal into momentum for the rest of the week.',
        ),
        'Dnes udělej tohle: Proměň dnešní úsilí v impuls pro zbytek týdenního tréninku.',
      );
    });
  });
}
