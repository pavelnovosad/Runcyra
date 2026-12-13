import 'package:athletics_app/localization/app_strings.dart';
import 'package:flutter_test/flutter_test.dart';

/// Czech is offered as a first-class language in the picker, but more than half
/// of the translated strings had their diacritics stripped — "Trenink",
/// "Vyziva", "Nastaveni". To a native speaker that reads the way "Trainng" and
/// "Nutritin" read in English: not as an accent-free variant but as a typo.
///
/// These tests pin the strings a user meets first, and guard against the whole
/// class of regression rather than just the instances fixed once.
/// Whole-word match with Czech letters counted as word characters.
///
/// Dart's `\b` is built on `[A-Za-z0-9_]`, so it treats 'é' as a boundary and
/// reports 'synchronizované' as containing the stripped form 'synchronizovan'.
const String _letter = r'A-Za-zÁ-ž';

bool _containsWord(String haystack, String word) {
  return RegExp(
    '(?<![$_letter])${RegExp.escape(word)}(?![$_letter])',
  ).hasMatch(haystack);
}

void main() {
  final czech = AppStrings('cs');

  String cs(String source) => czech.text(source);

  group('Czech navigation', () {
    test('the main tab labels are spelled correctly', () {
      expect(cs('Training'), 'Trénink');
      expect(cs('Nutrition'), 'Výživa');
      // rankings_screen calls this exact casing; the map used to only carry
      // the lowercase variant, so Czech users saw 'Hra Mode'.
      expect(cs('Game Mode'), 'Herní režim');
      expect(cs('Game mode'), 'Herní režim');
    });

    test('settings entry points are spelled correctly', () {
      expect(cs('Settings'), 'Nastavení');
      expect(cs('System language'), 'Jazyk systému');
    });

    test('account actions are spelled correctly', () {
      expect(cs('Sign in with Google'), 'Přihlásit se přes Google');
      expect(cs('Sign out'), 'Odhlásit se');
      expect(cs('Connected'), 'Připojeno');
    });
  });

  group('Czech spelling', () {
    // Forms that only exist as a diacritic-stripped mistake. Each would be a
    // real word only by accident, so their presence anywhere in a Czech string
    // means the accents were lost.
    // Every form here is a spelling that only exists as a dropped accent.
    // The list is the vocabulary actually found stripped in this codebase,
    // so a new entry reusing any of these spellings fails immediately.
    //
    // Matched on word boundaries, and nothing shorter than four characters:
    // 'me' or 'zon' as a bare substring would fire inside 'moment' and 'zona'.
    const strippedForms = <String>[
      'Aktualni',
      'Bilkoviny',
      'Brana',
      'Brzke',
      'Cekani',
      'Cely',
      'Cile',
      'Denni',
      'Dnesni',
      'Dokonceno',
      'Dokonci',
      'Doplnek',
      'Doporucene',
      'Exponaty',
      'Fanousci',
      'Herni',
      'Hlavni',
      'Hracska',
      'Jidla',
      'Jidlo',
      'Kalendar',
      'Kampane',
      'Kampanovy',
      'Laborator',
      'Lehke',
      'Lokalni',
      'Mesic',
      'Moralka',
      'Muzi',
      'Nacitani',
      'Napoj',
      'Nastaveni',
      'Nejlepsi',
      'Nejnovejsi',
      'Nizky',
      'Novy',
      'OBECNE',
      'Obecne',
      'Obed',
      'Obnovovani',
      'Odtrenuj',
      'Okoli',
      'Otevrit',
      'Ovladaci',
      'PROPOJENE',
      'Plan',
      'Planovano',
      'Pocet',
      'Pocitam',
      'Podminky',
      'Poznamka',
      'Poznamky',
      'Pred',
      'Prehled',
      'Prestiz',
      'Pridat',
      'Prihlaseni',
      'Pripojeno',
      'Pripojit',
      'Pripraveno',
      'Pripravenost',
      'Pripravuji',
      'Proc',
      'Promen',
      'Propojene',
      'Propojeni',
      'Rozdel',
      'Ruznorode',
      'Sdileni',
      'Sdilet',
      'Sladke',
      'Smycky',
      'Snazsi',
      'Snidane',
      'Snist',
      'Stahnout',
      'Stena',
      'Stred',
      'Svacina',
      'Svetly',
      'Swipuj',
      'Tepova',
      'Tezsi',
      'Trenink',
      'Treninky',
      'Trvani',
      'Turisticke',
      'Tyden',
      'UCET',
      'Ucet',
      'Ulozeno',
      'Ulozit',
      'Uroven',
      'Uzemi',
      'Vecere',
      'Vegetarianske',
      'Vsechny',
      'Vybaveni',
      'Vyckej',
      'Vykon',
      'Vysoky',
      'Vytvorit',
      'Vyziva',
      'Vyzivove',
      'Vyzva',
      'Vyzvy',
      'Vzdalenost',
      'Zaloha',
      'Zamers',
      'Zasady',
      'Zatez',
      'Zavrit',
      'Zebricek',
      'Zebricky',
      'Zeny',
      'Zivy',
      'Zlata',
      'Zona',
      'Zony',
      'Zpresnit',
      'Zrusit',
      'aktivnich',
      'aktualni',
      'bezce',
      'bezne',
      'bilkovin',
      'blizko',
      'cerstvost',
      'cile',
      'disciplina',
      'dokonceni',
      'dokonceno',
      'dokonci',
      'doporuceni',
      'dosazen',
      'exportovan',
      'faze',
      'hrace',
      'jidla',
      'kalendare',
      'kazda',
      'klicovy',
      'knihovne',
      'ktere',
      'kucharka',
      'kvalitni',
      'laboratore',
      'nacasovanim',
      'nacitani',
      'nejdulezitejsi',
      'nepodarilo',
      'obetoval',
      'odmen',
      'odmena',
      'odmenene',
      'odmeny',
      'odpocatejsi',
      'otevrit',
      'pisma',
      'planovano',
      'polozek',
      'pouziti',
      'povazuje',
      'prave',
      'pres',
      'prijmu',
      'pripravenost',
      'pristi',
      'prvni',
      'rezim',
      'sacharidu',
      'sloupcu',
      'soukromi',
      'spravnym',
      'spusteni',
      'synchronizovan',
      'tipu',
      'treninkem',
      'treninkoveho',
      'treninku',
      'treninky',
      'tuku',
      'tyden',
      'tydenniho',
      'ucet',
      'udelej',
      'ulozeno',
      'usili',
      'vyzev',
      'zadna',
      'zavod',
      'zbyva',
      'zebricek',
      'zebrizek',
      'ziskano',
      'zitrek',
      'zive',
      'zona',
      'zrusen',
      'zruseno',
    ];

    test('no Czech string carries a diacritic-stripped word', () {
      final offenders = <String>[];

      for (final source in AppStrings.debugTranslatedSources('cs')) {
        final translated = cs(source);
        for (final stripped in strippedForms) {
          if (_containsWord(translated, stripped)) {
            offenders.add('"$translated" contains "$stripped"');
            break;
          }
        }
      }

      expect(
        offenders,
        isEmpty,
        reason: 'diacritics were dropped:\n${offenders.join('\n')}',
      );
    });

    test('no dynamic replacement carries a diacritic-stripped word', () {
      // The exact-match map is not the only translation table: `text()` falls
      // through to a ~320-entry substring-replacement list, and the guard above
      // never walks it. Every value there reaches a user the same way.
      final offenders = <String>[];

      for (final value in AppStrings.debugDynamicReplacements('cs')) {
        for (final stripped in strippedForms) {
          if (_containsWord(value, stripped)) {
            offenders.add('"$value" contains "$stripped"');
            break;
          }
        }
      }

      expect(
        offenders,
        isEmpty,
        reason: 'diacritics were dropped:\n${offenders.join('\n')}',
      );
    });

    test('an untranslated string is returned unchanged, not mangled', () {
      const unknown = 'Some string with no Czech entry';

      expect(cs(unknown), unknown);
    });
  });
}
