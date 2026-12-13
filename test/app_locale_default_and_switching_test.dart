import 'package:athletics_app/localization/app_locale_controller.dart';
import 'package:athletics_app/localization/app_strings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  tearDown(() {
    AppStrings.debugClearTextCache();
  });

  group('AppLocaleController default & switching', () {
    test('default baseline is always English', () async {
      SharedPreferences.setMockInitialValues({});
      await AppLocaleController.instance.load();

      expect(AppLocaleController.instance.value, const Locale('en'));
      expect(AppLocaleController.instance.currentCode, 'en');
      expect(
        AppLocaleController.resolveSystemLocale(const Locale('cs')),
        const Locale('en'),
      );
    });

    test('switching to Czech updates value and persists', () async {
      SharedPreferences.setMockInitialValues({});
      final controller = AppLocaleController.instance;

      await controller.setLocaleCode('cs');
      expect(controller.value, const Locale('cs'));
      expect(controller.currentCode, 'cs');

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('app_locale_code'), 'cs');

      // Reloading retains user preference
      await controller.load();
      expect(controller.value, const Locale('cs'));
    });

    test('switching back to English updates value and persists', () async {
      SharedPreferences.setMockInitialValues({'app_locale_code': 'cs'});
      final controller = AppLocaleController.instance;
      await controller.load();
      expect(controller.currentCode, 'cs');

      await controller.setLocaleCode('en');
      expect(controller.value, const Locale('en'));
      expect(controller.currentCode, 'en');

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('app_locale_code'), 'en');
    });
  });

  group('English baseline and Czech translation correctness', () {
    test('Settings sections render in English when locale is en', () {
      final en = AppStrings('en');

      expect(
        en.text('SUBSCRIPTION & VIP MEMBERSHIP'),
        'SUBSCRIPTION & VIP MEMBERSHIP',
      );
      expect(
        en.text('APPLICATION & NETWORK MODE'),
        'APPLICATION & NETWORK MODE',
      );
      expect(
        en.text('GRAPHICS & HAPTICS (PERFORMANCE)'),
        'GRAPHICS & HAPTICS (PERFORMANCE)',
      );
      expect(en.text('AI COACH (COACH ENGINE)'), 'AI COACH (COACH ENGINE)');
      expect(
        en.text('CONNECTED FITNESS SERVICES'),
        'CONNECTED FITNESS SERVICES',
      );
      expect(en.text('LANGUAGE & REGION'), 'LANGUAGE & REGION');
      expect(en.text('GUIDE & COMPLIANCE'), 'GUIDE & COMPLIANCE');
      expect(en.text('ABOUT'), 'ABOUT');
      expect(en.text('Settings'), 'Settings');
      expect(en.text('Connected'), 'Connected');
      expect(en.text('Disconnected'), 'Disconnected');
      expect(en.text('Active'), 'Active');
      expect(en.text('Manage'), 'Manage');
      expect(en.text('Activate'), 'Activate');
      expect(en.text('Full Offline Mode'), 'Full Offline Mode');
      expect(en.text('Olympic Stadium Guide'), 'Olympic Stadium Guide');
      expect(
        en.text('Restore previous purchases'),
        'Restore previous purchases',
      );
    });

    test('Settings sections render in Czech when locale is cs', () {
      final cs = AppStrings('cs');

      expect(
        cs.text('SUBSCRIPTION & VIP MEMBERSHIP'),
        'PŘEDPLATNÉ & VIP ČLENSTVÍ',
      );
      expect(cs.text('APPLICATION & NETWORK MODE'), 'REŽIM APLIKACE A SÍTĚ');
      expect(
        cs.text('GRAPHICS & HAPTICS (PERFORMANCE)'),
        'GRAFIKA A HAPTIKA (VÝKON MOBILU)',
      );
      expect(cs.text('AI COACH (COACH ENGINE)'), 'AI TRENÉR (COACH ENGINE)');
      expect(
        cs.text('CONNECTED FITNESS SERVICES'),
        'PŘIPOJENÉ SPORTOVNÍ SLUŽBY',
      );
      expect(cs.text('LANGUAGE & REGION'), 'JAZYK A REGION');
      expect(cs.text('GUIDE & COMPLIANCE'), 'PRŮVODCE A REGULACE');
      expect(cs.text('ABOUT'), 'O APLIKACI');
      expect(cs.text('Settings'), 'Nastavení');
      expect(cs.text('Connected'), 'Připojeno');
      expect(cs.text('Disconnected'), 'Odpojeno');
      expect(cs.text('Active'), 'Aktivní');
      expect(cs.text('Manage'), 'Spravovat');
      expect(cs.text('Activate'), 'Aktivovat');
      expect(cs.text('Full Offline Mode'), 'Kompletní Offline Režim');
      expect(
        cs.text('Olympic Stadium Guide'),
        'Průvodce olympijským stadionem',
      );
      expect(cs.text('Restore previous purchases'), 'Obnovit dřívější nákupy');
    });

    test('Bottom navigation bar labels translate in both languages', () {
      final en = AppStrings('en');
      final cs = AppStrings('cs');

      const navLabels = ['Today', 'Training', 'Nutrition', 'Game', 'Profile'];

      expect(navLabels.map(en.text).toList(), [
        'Today',
        'Training',
        'Nutrition',
        'Game',
        'Profile',
      ]);
      expect(navLabels.map(cs.text).toList(), [
        'Dnes',
        'Trénink',
        'Výživa',
        'Hra',
        'Profil',
      ]);
    });

    test(
      'Reverse Czech lookup translates legacy Czech UI keys into English in en mode',
      () {
        final en = AppStrings('en');

        expect(en.text('Dnes'), 'Today');
        expect(en.text('Trénink'), 'Training');
        expect(en.text('Výživa'), 'Nutrition');
        expect(en.text('Hra'), 'Game');
        expect(en.text('Profil'), 'Profile');
        expect(en.text('Nastavení'), 'Settings');
        expect(en.text('Připojeno'), 'Connected');
        expect(en.text('Odpojeno'), 'Disconnected');
        expect(en.text('Aktivní'), 'Active');
        expect(
          en.text('PŘEDPLATNÉ & VIP ČLENSTVÍ'),
          'SUBSCRIPTION & VIP MEMBERSHIP',
        );
        expect(en.text('REŽIM APLIKACE A SÍTĚ'), 'APPLICATION & NETWORK MODE');
        expect(
          en.text('GRAFIKA A HAPTIKA (VÝKON MOBILU)'),
          'GRAPHICS & HAPTICS (PERFORMANCE)',
        );
        expect(en.text('JAZYK A REGION'), 'LANGUAGE & REGION');
      },
    );
  });
}
