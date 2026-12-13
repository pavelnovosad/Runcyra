import 'package:flutter_test/flutter_test.dart';

import 'package:athletics_app/localization/app_strings.dart';

void main() {
  tearDown(() {
    AppStrings.debugClearTextCache();
  });

  group('Czech localization coverage for Settings & Session Detail', () {
    test(
      'translates all newly audited Czech strings while keeping English intact',
      () {
        final cs = AppStrings('cs');
        final en = AppStrings('en');

        const expected = <String, String>{
          'FREE TIER': 'BEZPLATNÁ VERZE',
          'Biometrics & workout sync': 'Biometrie a synchronizace tréninků',
          'Steps, Sleep, HRV & Workouts': 'Kroky, spánek, HRV a tréninky',
          'Write workouts to Apple Health':
              'Zapisovat tréninky do Apple Health',
          'Write workouts to Health Connect':
              'Zapisovat tréninky do Health Connect',
          'Automatically save finished GPS runs to Health':
              'Automaticky uloží dokončené GPS běhy do Zdraví',
          'Share Performance Card': 'Sdílet výkonnostní kartu',
          'Send to Watch': 'Odeslat do hodinek',
          'Plan tomorrow': 'Naplánovat zítřek',
          'Close fuel gap': 'Doplnit energii',
          'Protect recovery': 'Chránit regeneraci',
          'Tune the notes': 'Doplnit poznámky',
          'Open streaks': 'Otevřít série',
        };

        for (final entry in expected.entries) {
          expect(cs.text(entry.key), entry.value);
          expect(en.text(entry.key), entry.key);
        }
      },
    );
  });
}
