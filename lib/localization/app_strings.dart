import 'package:flutter/material.dart';
import 'app_locale_controller.dart';

extension AppStringBuildContext on BuildContext {
  AppStrings get strings => AppStrings.of(this);
}

extension TranslatableString on String {
  String tr([BuildContext? context]) => AppStrings.resolve(context).text(this);

  /// Translate a template, then substitute `{name}` placeholders.
  ///
  /// String interpolation and translation do not mix: `'$count picks'.tr()`
  /// hands the *rendered* sentence to the lookup, which misses (the count is
  /// baked in) and falls through to substring replacement — producing half-Czech
  /// like "Trénink load 245". Worse, a literal with no words of its own, such as
  /// `'${athlete.name} • ${event}'`, has nothing to translate but its
  /// interpolated values, so an athlete called "Sarah Power" was rendered as
  /// "Sarah Výkon".
  ///
  /// Keep the placeholder in the key instead, so one stable key covers every
  /// value:
  ///
  /// ```dart
  /// Text('Level {from} to level {to}'.trWith({'from': a, 'to': b}))
  /// ```
  ///
  /// Substitution happens after translation, so the placeholders must survive
  /// into the translated string — a translation that drops one silently loses
  /// that value, which [AppStrings.debugMissingPlaceholders] checks for.
  String trWith(Map<String, Object?> args, [BuildContext? context]) {
    var result = AppStrings.resolve(context).text(this);
    for (final entry in args.entries) {
      result = result.replaceAll('{${entry.key}}', '${entry.value}');
    }
    return result;
  }

  /// Translate a count-dependent template.
  ///
  /// Czech agrees the noun with the number in three groups — 1 "trénink",
  /// 2–4 "tréninky", 0 and 5+ "tréninků" — so a single template cannot serve
  /// every count the way it can in English. The key carries all three forms
  /// separated by `|`, in the order one|few|many:
  ///
  /// ```dart
  /// Text('{n} session|{n} sessions|{n} sessions'.trPlural(count))
  /// ```
  ///
  /// English and German translations may repeat the same form twice; that is
  /// expected, not redundant.
  String trPlural(
    int count, [
    BuildContext? context,
    String placeholder = 'n',
  ]) {
    final translated = AppStrings.resolve(context).text(this);
    final forms = translated.split('|');
    final form = forms.length >= 3
        ? forms[AppStrings.pluralIndex(count)]
        : forms.first;
    return form.replaceAll('{$placeholder}', '$count');
  }
}

class AppStrings {
  AppStrings(this._languageCode);

  final String _languageCode;

  static AppStrings of(BuildContext context) {
    return AppStrings(Localizations.localeOf(context).languageCode);
  }

  static AppStrings resolve(BuildContext? context) {
    if (context != null) {
      return of(context);
    }
    return AppStrings(AppLocaleController.instance.currentCode);
  }

  static const Map<String, Map<String, String>>
  _translations = <String, Map<String, String>>{
    'cs': <String, String>{
      'World Athletics': 'Světová atletika',
      'Athletics': 'Atletika',
      'Main': 'Hlavní',
      'Training': 'Trénink',
      'Nutrition': 'Výživa',
      'Game': 'Hra',
      'Hra': 'Hra',
      'Game mode': 'Herní režim',
      // rankings_screen calls 'Game Mode' with a capital M; without this exact
      // key the lookup misses and substring replacement renders 'Hra Mode'.
      'Game Mode': 'Herní režim',
      'Profile': 'Profil',
      'Settings': 'Nastavení',
      'System language': 'Jazyk systému',
      'Language': 'Jazyk',
      'Choose the app language. The change applies immediately across the app.':
          'Vyber jazyk aplikace. Změna se projeví okamžitě v celé aplikaci.',
      'GENERAL': 'OBECNÉ',
      'ACCOUNT': 'ÚČET',
      'CONNECTED APPS': 'PROPOJENÉ APLIKACE',
      'ABOUT': 'O APLIKACI',
      'Active': 'Aktivní',
      'Manage': 'Spravovat',
      'Activate': 'Aktivovat',
      'Restore': 'Obnovit',
      'Free Tier': 'Bezplatná verze',
      'About': 'O aplikaci',
      'Personal Bests': 'Osobní rekordy',
      'Heart Rate Zones': 'Tepové zóny',
      'Equipment & Shoes': 'Vybavení a boty',
      'Settings & Integrations': 'Nastavení & Integrace',
      'Recovery & Rest Center': 'Centrum regenerace a odpočinku',
      'Training Planner & Blocks': 'Tréninkový plánovač & Bloky',
      'Scientific Lab & Diagnostics': 'Vědecká laboratoř & Diagnostika',
      'Command Deck (50+ modules & OS)': 'Command Deck (50+ modulů & OS)',
      'Sensors & Data Telemetry': 'Senzory & Telemetrie dat',
      'Connected Services (Strava, Garmin)':
          'Připojené služby (Strava, Garmin)',
      'Preferences & App Settings': 'Předvolby & Nastavení aplikace',
      'Fitness & Recovery': 'Kondice a regenerace',
      'Readiness': 'Připravenost',
      'Optimal': 'Optimální',
      'Workouts': 'Tréninky',
      'Recorded': 'Zaznamenáno',
      'Active Shoes': 'Aktivní boty',
      'Tracked': 'Sledováno',
      'Resting HR': 'Klidový tep',
      'Baseline': 'Základní hodnota',
      'LANGUAGE & REGION': 'JAZYK A REGION',
      'SUBSCRIPTION & VIP MEMBERSHIP': 'PŘEDPLATNÉ & VIP ČLENSTVÍ',
      'APPLICATION & NETWORK MODE': 'REŽIM APLIKACE A SÍTĚ',
      'GRAPHICS & HAPTICS (PERFORMANCE)': 'GRAFIKA A HAPTIKA (VÝKON MOBILU)',
      'AI COACH (COACH ENGINE)': 'AI TRENÉR (COACH ENGINE)',
      'CONNECTED FITNESS SERVICES': 'PŘIPOJENÉ SPORTOVNÍ SLUŽBY',
      'CLOUD BACKUP & ACCOUNT': 'CLOUD ZÁLOHA A ÚČET',
      'GUIDE & COMPLIANCE': 'PRŮVODCE A REGULACE',
      'Language change applies immediately across the app and training plan.':
          'Změna jazyka se okamžitě projeví v celé aplikaci a tréninkovém plánu.',
      'You can change or cancel your subscription anytime in your Apple ID settings.':
          'Předplatné můžete kdykoli změnit nebo zrušit v nastavení svého účtu Apple ID.',
      'You can change or cancel your subscription anytime in your Google Play account settings.':
          'Předplatné můžete kdykoli změnit nebo zrušit v nastavení vašeho účtu Google Play.',
      'You can change or cancel your subscription anytime in your Apple ID / Google account settings.':
          'Předplatné můžete kdykoli změnit nebo zrušit v nastavení vašeho Apple ID / Google účtu.',
      'Subscription unlocks full biomechanics, 3D stadium, and unlimited AI coach.':
          'Předplatné odemkne kompletní biomechaniku, 3D stadion a neomezeného AI trenéra.',
      'Full Offline Mode': 'Kompletní Offline Režim',
      'Cloud & Online Mode': 'Cloud a online režim',
      'Development Online Mode': 'Vývojový Online Režim',
      'Stand-alone mobile operation without cloud':
          'Stand-alone mobilní provoz bez cloudu',
      'Online cloud sync enabled': 'Online cloudová synchronizace aktivní',
      'Connected to PC server (localhost)':
          'Připojeno k PC serveru (localhost)',
      'Everything runs 100% locally on device. 26 disciplines, biometrics, AI coach, and 3D stadium work without internet.':
          'Vše běží 100% lokálně na zařízení. 26 disciplín, biometrie, AI kouč i 3D stadion fungují bez internetu.',
      'Synchronizes your workouts, recovery, and backups securely with cloud services.':
          'Bezpečně synchronizuje vaše tréninky, regeneraci a zálohy s cloudovými službami.',
      'App connects to local development server on PC.':
          'Aplikace se připojuje k lokálnímu vývojovému serveru na počítači.',
      'Graphics profile and haptics adapt to battery state and CPU temperature.':
          'Grafický profil a haptika se adaptují na stav baterie a teplotu procesoru.',
      '3D Stadium graphics profile': 'Grafický profil 3D stadionu',
      'Phone haptic feedback': 'Haptická odezva telefonu',
      'Tactile feedback on start, foot strike, and breaking records':
          'Hmatová odezva při startu, došlapu a překonání rekordu',
      'Test haptics': 'Vyzkoušet haptiku',
      '3D spatial background effects': '3D prostorové efekty pozadí',
      'Enable stadium spatial mesh and particle effects':
          'Povolit prostorovou síť stadionu a částicové efekty',
      'Olympic Stadium Guide': 'Průvodce olympijským stadionem',
      'World Athletics rules, running cadence, and technique':
          'Pravidla World Athletics, rytmus běhu a technika',
      'Health protection policy & WADA ISPP compliance':
          'Zásady ochrany zdraví a WADA ISPP shoda',
      '100% local storage, zero tracking, and biometric protection':
          '100% lokální úložiště, nulové sledování a ochrana biometrie',
      '100 lifestyle, biomechanics, and terrain variables power AI recommendations.':
          '100 proměnných životního stylu, biomechaniky a terénu pohání AI doporučení.',
      'Lifestyle, recovery, and terrain configuration':
          'Konfigurace životního stylu, regenerace a terénu',
      'Configure': 'Konfigurovat',
      'Data is encrypted and securely backed up in the cloud.':
          'Data jsou šifrována a bezpečně zálohována v cloudu.',
      'Sign in to sync and restore data after reinstalling.':
          'Přihlaste se pro synchronizaci a obnovení dat po přeinstalaci.',
      'Cloud backup active': 'Cloudová záloha aktivní',
      'Sign in to sync data': 'Přihlaste se pro synchronizaci dat',
      'Download workouts and stats from cloud':
          'Stáhnout tréninky a statistiky z cloudu',
      'Workouts from Garmin watches and Strava automatically sync to your athletic profile.':
          'Tréninky z hodinek Garmin a sítě Strava se automaticky synchronizují do vašeho atletického profilu.',
      'Automatic run sync': 'Automatická synchronizace běhů',
      'Activities, heart rate, and sleep':
          'Aktivity, tepová frekvence a spánek',
      'App version': 'Verze aplikace',
      'Privacy & Data (GDPR)': 'Soukromí & Data (GDPR)',
      'Connect Strava': 'Připojit Strava',
      'Choose a connection method to sync your training activities.':
          'Vyberte způsob propojení pro synchronizaci vašich tréninkových aktivit.',
      'Official Strava browser authorization':
          'Oficiální autorizace Strava v prohlížeči',
      'Test connection (Sandbox)': 'Testovací připojení (Sandbox)',
      'Connection simulation failed.': 'Chyba při simulaci připojení.',
      'Garmin Connect Authorization': 'Autorizace Garmin Connect',
      '1. Click "Authorize" in the opened Garmin window.':
          '1. Klikněte na "Povolit" (Authorize) na otevřené stránce Garmin.',
      '2. Wait for redirect back to the app.':
          '2. Počkejte na přesměrování zpět do aplikace.',
      '3. Connection will complete automatically.':
          '3. Připojení se dokončí automaticky.',
      'Simulate connection (Sandbox)': 'Simulovat připojení (Sandbox)',
      'Disconnect Garmin Connect?': 'Odpojit Garmin Connect?',
      'This will stop automatic activity and wellness data sync from Garmin. Your existing data will remain.':
          'Tímto zastavíte automatickou synchronizaci aktivit a wellness dat z Garminu. Vaše stávající data v aplikaci zůstanou.',
      'Disconnect Garmin': 'Odpojit Garmin',
      'Failed to connect to Garmin Connect.':
          'Chyba při připojování k Garmin Connect.',
      'Purchases restored successfully!': 'Nákupy byly úspěšně obnoveny!',
      'No previous purchases found.': 'Žádné dřívější nákupy nebyly nalezeny.',
      'Manage subscription in store': 'Spravovat předplatné v obchodě',
      'Restore previous purchases': 'Obnovit dřívější nákupy',
      'Unlock full potential with premium membership':
          'Odemkněte plný potenciál s prémiovým členstvím',
      'No ads and double XP boost': 'Odstraněné reklamy a dvojnásobný XP boost',
      'Advanced metrics, satellite maps, and 100% ad-free':
          'Pokročilé metriky, satelitní mapy a vše bez reklam',
      'Bioenergetics, lactate curves, and 100% ad-free':
          'Bioenergetika, laktátové křivky a vše bez reklam',
      'Telemetry & Data Unlock': 'Telemetrie & Odemknutí dat',
      'History is loading...': 'Historie se načítá...',
      'Equipment stats are loading...': 'Statistiky vybavení se načítají...',
      'pairs': 'párů',
      'Google Sign-In': 'Přihlášení přes Google',
      'Sign in to restore data after reinstalling the app':
          'Přihlaste se, aby bylo možné obnovit data po přeinstalaci aplikace',
      'Add the AWS credentials to enable sign-in':
          'Pro přihlášení přidejte AWS přihlašovací údaje',
      'Not set': 'Nenastaveno',
      'Connected': 'Připojeno',
      'Disconnected': 'Odpojeno',
      'AWS user ID: ': 'AWS ID uživatele: ',
      'Sign in with Google': 'Přihlásit se přes Google',
      'Sign out': 'Odhlásit se',
      'Restore data': 'Obnovit data',
      'Backup Diagnostics': 'Diagnostika zálohy',
      'Refreshing...': 'Obnovuji...',
      'Refresh diagnostics': 'Obnovit diagnostiku',
      'Connect': 'Připojit',
      'Disconnected from Strava': 'Strava byla odpojena',
      'Failed to connect to Strava': 'Připojení ke Stravě se nezdařilo',
      'Sync your activities automatically':
          'Synchronizujte aktivity automaticky',
      'Coach plánuje celý týden, ale po dokončených a odreviewovaných session umí přestavět i další dny.':
          'Coach plánuje celý týden, ale po dokončených a zrevidovaných session umí přestavět i další dny.',
      'Běh': 'Běh',
      'Kolo': 'Kolo',
      'Cyklo detail': 'Cyklo detail',
      'Cyklostezky': 'Cyklostezky',
      'Export overlaye se nepovedl: \$e': 'Export overlaye se nepovedl: \$e',
      'Export souhrnu, trasy a splitů do PNG.':
          'Export souhrnu, trasy a splitů do PNG.',
      'Otevřít overlaye': 'Otevřít overlaye',
      'Počet sloupců': 'Počet sloupců',
      'Počítám hexy': 'Počítám hexy',
      'Sdílení overlaye bylo zrušeno.': 'Sdílení overlaye bylo zrušeno.',
      'Sdílení overlaye se nepovedlo: \$e':
          'Sdílení overlaye se nepovedlo: \$e',
      'Sdílet': 'Sdílet',
      'Sledovat mě': 'Sledovat mě',
      'Statistiky mapy': 'Statistiky mapy',
      'Stáhnout overlaye': 'Stáhnout overlaye',
      'Světlý text': 'Světlý text',
      'Sync do kalendáře': 'Sync do kalendáře',
      'Turistické': 'Turistické',
      'Uložit PNG': 'Uložit PNG',
      'Velikost písma': 'Velikost písma',
      'Vše': 'Vše',
      'Privacy Policy': 'Zásady ochrany soukromí',
      'Terms of Service': 'Podmínky použití',
      'Strava Authorization': 'Autorizace Strava',
      '1. Click "Authorize" in the Strava page that opened':
          '1. Na otevřené stránce Strava klikněte na "Authorize"',
      '2. Wait for redirect back to app':
          '2. Počkejte na přesměrování zpět do aplikace',
      '3. Connection will complete automatically':
          '3. Propojení se dokončí automaticky',
      'OK': 'OK',
      'Disconnect Strava?': 'Odpojit Stravu?',
      'This will stop syncing activities from Strava. Your existing synced activities will remain in the app.':
          'Toto zastaví synchronizaci aktivit ze Stravy. Již synchronizované aktivity v aplikaci zůstanou.',
      'Cancel': 'Zrušit',
      'Disconnect': 'Odpojit',
      'Complete sign-in in the opened Google window.':
          'Dokončete přihlášení v otevřeném Google okně.',
      'Sign out of Google account?': 'Odhlásit Google účet?',
      'This will disconnect the Google account and cloud restore will not be available until you sign in again.':
          'Toto odpojí Google účet a obnova z cloudu nebude dostupná, dokud se znovu nepřihlásíte.',
      'Google account disconnected.': 'Google účet byl odpojen.',
      'Could not launch URL': 'URL se nepodařilo otevřít',
      'Strava': 'Strava',
      'Open Privacy Policy': 'Otevřít zásady ochrany soukromí',
      'Failed to load profile': 'Profil se nepodařilo načíst',
      'Today Brief': 'Dnešní doporučení',
      'CONFIDENCE: ': 'SPOLEHLIVOST: ',
      'FRESHNESS: ': 'ČERSTVOST: ',
      'LIVE': 'AKTUÁLNÍ',
      'Not closed yet': 'Zatím nedokončeno',
      'session done': 'trénink dokončen',
      'sessions done': 'tréninky dokončené',
      'Failed to establish database connection with Runcyra backend.':
          'Nepodařilo se navázat spojení se serverem Runcyra.',
      'No active training priorities': 'Žádné aktivní priority tréninku',
      'Priorities will appear here once the coach schedules activities.':
          'Priority se zobrazí, jakmile kouč naplánuje vaše aktivity.',
      'WHAT NOW?': 'Jak na to?',
      'Fuel': 'Výživa',
      'Recovery': 'Regenerace',
      'AI Coach Chat': 'AI Trenér Chat',
      'Coach Persona': 'Osobnost kouče',
      'Listening...': 'Naslouchám...',
      'Playing Coach Voice...': 'Přehrávám hlas kouče...',
      'Simulated Voice': 'Simulovaný hlas',
      'Data Nerd': 'Datový analytik',
      'Tough Love Sergeant': 'Drilový seržant',
      'Zen Master': 'Zenový mistr',
      'Cheerleader': 'Motivátor',
      'CRITICAL': 'KRITICKÉ',
      'WARNING': 'VAROVÁNÍ',
      'Critical wear: Cushioning integrity is at \$percentage%. Consider replacing this shoe.':
          'Kritické opotřebení: Integrita tlumení je na \$percentage%. Zvažte výměnu této boty.',
      'Shoe exceeded 500 km: \$distance km. Cushioning integrity is \$percentage%.':
          'Bota překročila 500 km: \$distance km. Integrita tlumení je \$percentage%.',
      'Low cushioning: Integrity is at \$percentage%. We recommend adding a new pair to rotation.':
          'Nízké tlumení: Integrita je na \$percentage%. Doporučujeme zařadit nový pár do rotace.',
      '4x100m Relay Race': 'Štafetový závod 4x100m',
      'Start Relay Race': 'Spustit štafetový závod',
      'Submit Baton Pass': 'Předat kolík',
      'Tap in the zone!': 'Klepněte v zóně!',
      'Perfect Exchange!': 'Dokonalá předávka!',
      'Good Exchange': 'Dobrá předávka',
      'Poor Exchange': 'Slabá předávka',
      'Baton Dropped!': 'Kolík upuštěn!',
      'Disqualified!': 'Diskvalifikace!',
      'Total Time': 'Celkový čas',
      'Place': 'Místo',
      'Time Saved': 'Ušetřený čas',
      'Dismiss': 'Zavřít',
      'Rival Teams': 'Soupeřící týmy',
      'Leg': 'Úsek',
      'Exchanges': 'Předávky',
      'Baton pass minigame': 'Minihra s předáváním kolíku',
      'Rewards': 'Odměny',
      'Combined Events': 'Víceboje',
      'Decathlon': 'Desetiboj',
      'Heptathlon': 'Sedmiboj',
      'Start Combined Event': 'Spustit víceboj',
      'Rivals': 'Soupeři',
      'Current Event': 'Aktuální disciplína',
      'Total Score': 'Celkové skóre',
      'Projected Score': 'Předpokládané skóre',
      'Standings': 'Pořadí',
      'Diamond League': 'Diamantová liga',
      'Foul!': 'Přešlap!',
      'Perfect Attempt!': 'Dokonalý pokus!',
      'Good Attempt': 'Dobrý pokus',
      'Poor Attempt': 'Slabý pokus',
      'Minigame Active': 'Minihra aktivní',
      'Submit Attempt': 'Odeslat pokus',
      'Submit Performance': 'Odeslat výkon',
      'Training Zone Calibration': 'Kalibrace tréninkových zón',
      'Training Zone Calibration Center': 'Kalibrační centrum tréninkových zón',
      'Auto-Adapt to Training Data': 'Automatická adaptace z tréninků',
      'If enabled, zones are automatically updated based on your peak heart rate and paces from workouts.':
          'Pokud je zapnuto, zóny se automaticky přepočítají podle vašich maximálních hodnot z reálných tréninků.',
      'Manual Test Calculators': 'Manuální testy & kalkulačky',
      'History Estimator': 'Historický odhad (30 dní)',
      'Calculate Zones': 'Spočítat zóny',
      'Save & Apply': 'Uložit a použít',
      'Cooper 12-Min Test': 'Cooperův 12minutový test',
      'Karvonen HRR': 'Karvonenova metoda (HRR)',
      'LTHR (Joe Friel)': 'LTHR (práh podle Friela)',
      'FTP (Power)': 'FTP (silový práh)',
      'Threshold Parameter': 'Prahový parametr',
      'Enter the test result value below to calibrate your zones.':
          'Zadejte výsledek testu pro přepočítání zón.',
      'Current Zones': 'Aktuální zóny',
      'Calculated Zones': 'Vypočítané zóny',
      'Estimated from past 30 days': 'Odhadnuto z posledních 30 dní',
      'The app analyzed your real training activity over the last 30 days and derived the following key parameters for your training zones.':
          'Aplikace zanalyzovala Vaši reálnou tréninkovou aktivitu za posledních 30 dní a odvodila následující klíčové parametry pro Vaše tréninkové zóny.',
      'Do you want to apply these parameters and completely reconfigure your heart rate, pace and power zones based on real data?':
          'Chcete tyto parametry použít a kompletně přenastavit své tepové, tempové a wattové zóny podle reálných dat?',
      'Max Heart Rate (HRmax)': 'Maximální srdeční tep (HRmax)',
      'Resting Heart Rate (HRrest)': 'Klidový srdeční tep (HRrest)',
      'Lactate Threshold HR (LTHR)': 'Laktátový práh (LTHR)',
      '12-Minute Distance': 'Vzdálenost za 12 minut',
      'Functional Threshold Power (FTP)': 'Funkční prahový výkon (FTP)',
      'Estimated Max HR': 'Odhadovaný max. tep',
      'Estimated Resting HR': 'Odhadovaný klidový tep',
      'Estimated LTHR': 'Odhadovaný LTHR',
      'Recalibrate Now': 'Spustit rekalibraci',
      'Auto-Adaptive: Active': 'Auto-adaptace: Aktivní',
      'Edit heart rate parameters': 'Upravit parametry srdečního tepu',
      'Resting HR (bpm)': 'Klidový tep (bpm)',
      'Edit Heart Rate Settings': 'Upravit nastavení srdečního tepu',
      'Invalid values entered. Please check that Max HR and Resting HR are in standard ranges.':
          'Zadány neplatné hodnoty. Zkontrolujte prosím rozsahy.',
      'Card Theme': 'Vzhled karty',
      'Classic': 'Klasický',
      'Cyberpunk': 'Cyberpunk',
      'Dark Neon': 'Temný neon',
      'Minimalist': 'Minimalistický',
      'Shoe rotation stats': 'Statistiky rotace bot',
      'Locker Rotation': 'Rotace z výbavy',
      // Icon-only controls carry their label as a tooltip, and that tooltip
      // is what a screen reader announces. Without these entries every one
      // of them stays English.
      'Back': 'Zpět',
      'Forward': 'Vpřed',
      'Help': 'Nápověda',
      'Send': 'Odeslat',
      'More information': 'Více informací',
      'Notifications': 'Oznámení',
      'Sound on': 'Zapnout zvuk',
      'Pause': 'Pozastavit',
      'Bluetooth': 'Bluetooth',
      'Enter fullscreen': 'Na celou obrazovku',
      'Exit fullscreen': 'Ukončit celou obrazovku',
      'Collapse': 'Sbalit',
      'Expand': 'Rozbalit',
      'Bookmark': 'Uložit',
      'Favourite': 'Oblíbené',
      'Scan code': 'Naskenovat kód',
      'Connection': 'Připojení',
      'Spatial audio': 'Prostorový zvuk',
      'Sensors': 'Senzory',
      'Insights': 'Přehledy',
      'Lab': 'Laboratoř',
      'Previous month': 'Předchozí měsíc',
      'Next month': 'Další měsíc',
      'More options': 'Další možnosti',
      'Confirm': 'Potvrdit',
      'Previous': 'Předchozí',
      'Next': 'Další',
      'Previous week': 'Předchozí týden',
      'Next week': 'Další týden',
      'Previous day': 'Předchozí den',
      'Next day': 'Další den',
      'My location': 'Moje poloha',
      'Fantasy pick': 'Fantasy tip',
      'Presets': 'Předvolby',
      'Reset': 'Resetovat',
      'Open': 'Otevřít',
      'Decrease': 'Snížit',
      'Increase': 'Zvýšit',
      'Add water': 'Přidat vodu',
      // Bulk UI localisation pass: strings that were rendered in English
      // regardless of the selected language until they were wrapped in .tr().
      '2 LIVE': '2 ŽIVĚ',
      '30-Day Workload Trend': 'Trend zátěže za 30 dní',
      '36h Carb Load Strategy': 'Strategie sacharidové superkompenzace 36h',
      '3D Campus World': '3D svět kampusu',
      '3D Coach Core': 'Jádro 3D trenéra',
      '6 ads total today. The first one pays 50 XP, then five more pay 10 XP each.':
          'Dnes celkem 6 reklam. První dá 50 XP, dalších pět po 10 XP.',
      '9:16 AI REEL / STORY STUDIO': '9:16 AI STUDIO PRO REELS / STORIES',
      'A coach week should be staged, not merely survived.':
          'Trenérský týden se má režírovat, ne jen přežít.',
      'A day arranged around leverage, not around empty hours.':
          'Den postavený kolem páky, ne kolem prázdných hodin.',
      'A denser badge wall with cleaner category progress, faster scanning and a more collectible feel.':
          'Hustší zeď odznaků s přehlednějším postupem v kategoriích, rychlejším čtením a silnějším sběratelským pocitem.',
      'A live rival card appears as soon as the leaderboard has another athlete near your lane.':
          'Jakmile je v žebříčku další atlet blízko tvé dráhy, objeví se živá karta soupeře.',
      'A premium progression system for PBs, calibrated by event type and current performance banding.':
          'Prémiový systém progrese pro PB, kalibrovaný podle typu disciplíny a aktuálního výkonnostního pásma.',
      'A quick newsroom briefing on what dominates this feed right now, which source is carrying the most weight, and how much of it you already marked to revisit.':
          'Rychlý brífink ze zpravodajství: co teď feedu dominuje, který zdroj má největší váhu a kolik z toho sis už označil k pozdějšímu návratu.',
      'A strong activity detail should not stop at interpretation. It should make the next smart action obvious.':
          'Dobrý detail aktivity nemá skončit u interpretace. Má ti jasně ukázat další chytrý krok.',
      'A strong game hub should always make the next return visit feel obvious: one more session, one more meet, one more rival gap to close.':
          'Silný herní hub má vždycky zařídit, aby další návrat působil samozřejmě: ještě jeden trénink, ještě jeden závod, ještě jedna ztráta na soupeře, kterou jde smazat.',
      'A strong plan is not just physiologically smart. It also survives real weeks, protects key sessions, and recovers quickly when things slip.':
          'Silný plán není jen fyziologicky chytrý. Přežije i reálné týdny, ochrání klíčové tréninky a rychle se zotaví, když se něco zvrtne.',
      'A stronger game loop should summarize what shifted while you were away instead of dropping you back into the academy cold.':
          'Silnější herní smyčka by měla shrnout, co se změnilo během tvé nepřítomnosti, místo aby tě vrátila do akademie bez kontextu.',
      'A tighter read on where the academy is pushing right now, from event identity to rank pressure.':
          'Přesnější pohled na to, kam akademie právě teď tlačí – od identity disciplíny po tlak žebříčku.',
      'ABORTOVAT': 'PŘERUŠIT',
      'AI Fueling Coach': 'AI kouč doplňování energie',
      'AI Shoewise Route Planner': 'AI plánovač tras Shoewise',
      'AI Supercompensation': 'AI Superkompenzátor',
      'EXPONENTIAL\n(Scientific)': 'EXPONENCIÁLNÍ\n(Vědecký)',
      'LINEAR\n(Classic)': 'LINEÁRNÍ\n(Klasický)',
      'STEP\n(Drop)': 'SKOKOVÝ\n(Náhlý Drop)',
      'DAYS UNTIL RACE': 'DNŮ DO STARTU ZÁVODU',
      'CURRENT FITNESS (CTL)': 'AKTUÁLNÍ KONDICE (CTL)',
      'CURRENT FATIGUE (ATL)': 'AKTUÁLNÍ ÚNAVA (ATL)',
      'PROJECTED FITNESS BIOMETRICS': 'PROJEKTOVANÁ BIOMETRIKA KONDICE',
      'AI TAPERING RECOMMENDATIONS': 'AI DOPORUČENÍ K TAPERINGU',
      'ANALYSIS AND RECOMMENDED PROTOCOL': 'ANALÝZA A DOPORUČENÝ PROTOKOL',
      'Reset to my actual data': 'Vrátit na moje skutečná čísla',
      'EXPONENTIAL TAPER': 'EXPONENCIÁLNÍ TAPER',
      'LINEAR TAPER': 'LINEÁRNÍ TAPER',
      'STEP TAPER': 'SKOKOVÝ TAPER',
      'ATHLETICS PB STORY': 'ATLETICKÁ PB STORY',
      'AUTONOMIC NERVOUS SYSTEM RECOVERY':
          'REGENERACE AUTONOMNÍHO NERVOVÉHO SYSTÉMU',
      'Academy Vitals': 'Vitální ukazatele akademie',
      'Academy pulse': 'Puls akademie',
      'Accept Result': 'Přijmout výsledek',
      'Acceptable Use': 'Přijatelné užívání',
      'Acceptance of Terms': 'Souhlas s podmínkami',
      'Action Potential AP': 'Akční potenciál AP',
      'Action Steps': 'Konkrétní kroky',
      'Active Co-op Challenges': 'Aktivní kooperativní výzvy',
      'Active Source Layer': 'Aktivní zdrojová vrstva',
      'Active filters': 'Aktivní filtry',
      'Activity Feed': 'Kanál aktivit',
      'just now': 'právě teď',
      'Friend': 'Přítel',
      'Activity saved to training log':
          'Aktivita uložena do tréninkového deníku',
      'Activity type': 'Typ aktivity',
      'Acute-to-Chronic Ratio': 'Poměr akutní a chronické zátěže',
      'Adaptation opportunities': 'Příležitosti k adaptaci',
      'Adaptation scorecard': 'Hodnocení adaptace',
      'Add & Continue': 'Přidat & pokračovat',
      'Add Equipment': 'Přidat vybavení',
      'Add More Equipment': 'Přidat další vybavení',
      'Add Nutrition': 'Přidat výživu',
      'Add Record': 'Přidat záznam',
      'Add another discipline': 'Přidat další disciplínu',
      'Add first record': 'Přidat první záznam',
      'Add shoes, spikes, and bikes, then link them to activities so every kilometer is tracked automatically.':
          'Přidej boty, tretry a kola a propoj je s aktivitami, ať se každý kilometr započítá automaticky.',
      'Add your own item to the database and library':
          'Přidej si vlastní položku do databáze a knihovny',
      'Advanced Metrics': 'Pokročilé metriky',
      'Advanced profile tools': 'Pokročilé nástroje profilu',
      'Anytime': 'Kdykoli',
      'App Focus Mode': 'Režim soustředění aplikace',
      'Apple Watch can flow in cleanly through Apple Health. Garmin and COROS can feed the same dashboard too when they sync into Apple Health or Health Connect.':
          'Apple Watch se dají čistě napojit přes Apple Health. Garmin a COROS můžou plnit stejný přehled taky, pokud se synchronizují do Apple Health nebo Health Connect.',
      'Apply a real plan correction here instead of opening a deeper lane first.':
          'Udělej tady skutečnou korekci plánu místo toho, abys nejdřív otevíral hlubší úroveň.',
      'Apply the coach decision directly to the next unfinished workout instead of only reading advice.':
          'Použij rozhodnutí kouče rovnou na další nedokončený trénink, místo aby sis jen četl radu.',
      'Athlete Academy': 'Akademie atleta',
      'Athlete Watchlist': 'Sledovaní atleti',
      'Athlete blueprint': 'Plán atleta',
      'Athletics Campus': 'Atletický kampus',
      'Athletics Leaderboard': 'Atletický žebříček',
      'Athletics Newsroom': 'Atletická redakce',
      'Athletics Watchlist': 'Sledovaní atleti',
      'Automatically recalculated from your saved activities and current filters.':
          'Automaticky přepočítáno z tvých uložených aktivit a aktuálních filtrů.',
      'Autopilot cues': 'Pokyny autopilota',
      'Avg readiness': 'Prům. připravenost',
      'BACK': 'ZPĚT',
      'BANISTER IMPULSE-RESPONSE MODEL': 'BANISTERŮV MODEL IMPULS-ODEZVA',
      'BENEFITS & PHYSIOLOGY': 'PŘÍNOSY & FYZIOLOGIE',
      'BIOENERGETICS MAP': 'MAPA BIOENERGETIKY',
      'BOTA A': 'BOTA A',
      'BOTA B': 'BOTA B',
      'Back to world': 'Zpět do světa',
      'Barcode not found': 'Čárový kód nenalezen',
      'Basic Information': 'Základní informace',
      'Behavior goals': 'Cíle v chování',
      'Benchmark gaps': 'Mezery oproti benchmarkům',
      'Best next move': 'Nejlepší další krok',
      'Block momentum': 'Dynamika bloku',
      'Block narrative': 'Příběh bloku',
      'Block roadmap': 'Plán bloku',
      'Bolest achilovky (Achilles Soreness)': 'Bolest achilovky',
      'Bolest kolene (Knee Strain)': 'Bolest kolene',
      'Build your equipment locker': 'Vybuduj si svou skříňku s vybavením',
      'Build your run and bike ladder': 'Postav si žebříček pro běh a kolo',
      'Build your\\nnutrition system': 'Vybuduj si\\nsystém výživy',
      'Built in RUNCYRA': 'Vytvořeno v RUNCYRA',
      'By accessing or using RUNCYRA ("the App"), you agree to be bound by these Terms of Service. If you do not agree to these terms, please do not use the App.':
          'Přístupem k aplikaci RUNCYRA („aplikace“) nebo jejím používáním souhlasíš s těmito podmínkami služby. Pokud s těmito podmínkami nesouhlasíš, aplikaci prosím nepoužívej.',
      'CARBOHYDRATE ABSORPTION & OSMOLARITA':
          'VSTŘEBÁVÁNÍ SACHARIDŮ & OSMOLARITA',
      'CARDIOVASCULAR DRIFT & AEROBIC EFFICIENCY':
          'KARDIOVASKULÁRNÍ DRIFT & AEROBNÍ EFEKTIVITA',
      'Cardiovascular Drift (PW:HR)': 'Kardiovaskulární drift (PW:HR)',
      'AEROBICALLY STABLE (EFFICIENT)': 'AEROBNĚ STABILNÍ (EFEKTIVNÍ)',
      'MILD CARDIOVASCULAR DRIFT': 'MÍRNÝ KARDIOVASKULÁRNÍ DRIFT',
      'METABOLIC DECOUPLING (FATIGUE)': 'METABOLICKÝ DECOUPLING (ÚPADEK)',
      'MEASURED HR DRIFT (BPM)': 'ZMĚŘENÝ TEPOVÝ DRIFT (BPM)',
      'TEST HR DRIFT (BPM)': 'TESTOVACÍ TEPOVÝ DRIFT (BPM)',
      'Reset to measured value': 'Vrátit na naměřenou hodnotu',
      'BLOOD PLASMA': 'KREVNÍ PLAZMA',
      'GLYCOGEN RESERVE': 'GLYKOGENOVÁ REZERVA',
      'CARDIAC STROKE VOLUME': 'RÁZOVÝ OBJEM SRDCE',
      '3D HEART CHAMBER & CARDIOMATRIX': '3D SRDEČNÍ KOMORA & KARDIOMATRIX',
      'Ventricular pulsation, systolic contraction & stress zones':
          'Pulsace komor, systolický stah & zátěžové zóny',
      'SHOW 3D': 'ZOBRAZIT 3D',
      'HIDE 3D': 'SKRÝT 3D',
      'Tactical Race Plan': 'Taktický závodní plán',
      'AVERAGE PACE': 'PRŮMĚRNÉ TEMPO',
      'START RACE WITH THIS PACER': 'SPUSTIT ZÁVOD S TÍMTO PACEREM',
      'ENERGY MATRIX & GLYCOGEN': 'ENERGETICKÁ MATRICE & GLYKOGEN',
      'WATCH THE WALL': 'POZOR NA ZEĎ',
      'STABLE FUEL': 'STABILNÍ PALIVO',
      'Calories burned': 'Spáleno kalorií',
      'Carbohydrates': 'Sacharidy',
      'Hourly expenditure': 'Výdej za hodinu',
      'Fluid loss': 'Ztráta tekutin',
      'Swipe finger across the graph to inspect route kilometers':
          'Posuňte prstem po grafu pro prozkoumání kilometrů tratě',
      'CHALLENGES': 'VÝZVY',
      'CHRONO-THERMAL CONTRAST': 'CHRONO-TERMÁLNÍ KONTRAST',
      'Chronic Load & TSB': 'Chronická zátěž & TSB',
      'The ratio between long-term fitness (CTL), short-term fatigue (ATL) and form (TSB). Calculated from your logged workouts, not from an idealized model.':
          'Poměr mezi dlouhodobou kondicí (CTL), krátkodobou únavou (ATL) a výslednou formou (TSB). Počítáno z tvých zaznamenaných tréninků, ne z modelového příkladu.',
      'Failed to load data': 'Data se nepodařilo načíst',
      'NOTHING TO MODEL YET': 'ZATÍM NENÍ CO MODELOVAT',
      'THE CURVE IS STILL ACCUMULATING': 'KŘIVKA SE JEŠTĚ NABÍJÍ',
      'CTL (FITNESS) vs. ATL (FATIGUE) CURVES':
          'KŘIVKY CTL (KONDICE) vs. ATL (ÚNAVA)',
      'PLANNED TOMORROW SESSION (TSS)': 'PLÁNOVANÝ ZÍTRAJŠÍ TRÉNINK (TSS)',
      'FITNESS (CTL)': 'KONDICE (CTL)',
      'FATIGUE (ATL)': 'ÚNAVA (ATL)',
      'FORM (TSB BALANCE)': 'FORMA (TSB BALANCE)',
      'ACWR RATIO (GABBETT)': 'ACWR POMĚR (GABBETT)',
      'CLAIM REWARD': 'VYZVEDNOUT ODMĚNU',
      'COACH NOTES': 'POZNÁMKY TRENÉRA',
      'Calendar Overview': 'Přehled kalendáře',
      'Camera': 'Fotoaparát',
      'Campaign systems, district lore, vendor archives, museum records and live chronicle layers for the athletics campus.':
          'Systémy kampaní, příběhy jednotlivých čtvrtí, archivy obchodníků, muzejní záznamy a živé kronikářské vrstvy pro atletický kampus.',
      'Career Mode': 'Kariérní režim',
      'Catch when synced physiology and lived reality stop telling the same story.':
          'Zachyť moment, kdy si synchronizovaná fyziologie a to, co reálně prožíváš, přestanou odpovídat.',
      'Catch where the plan is drifting away from real proof.':
          'Zachyť, kde se plán vzdaluje od reálných důkazů.',
      'Change Photo': 'Změnit fotku',
      'Change route': 'Změnit trasu',
      'Changes to Terms': 'Změny podmínek',
      'Changes to This Policy': 'Změny těchto zásad',
      'Checklist': 'Kontrolní seznam',
      'Choose Photo Source': 'Vyber zdroj fotky',
      'Choose a Badge': 'Vyber odznak',
      'Choose the cleanest way to add the next training signal so this screen keeps feeling like forward momentum.':
          'Vyber nejčistší způsob, jak přidat další tréninkový signál, aby tahle obrazovka pořád působila jako pohyb vpřed.',
      'Circadian Optimizer': 'Cirkadiánní optimalizátor',
      'Clear all': 'Vymazat vše',
      'Clear filters': 'Zrušit filtry',
      'Clear this showcase slot': 'Vyprázdnit tento slot vitríny',
      'Closed athletics world': 'Uzavřený atletický svět',
      'Club Season': 'Klubová sezóna',
      'Club and community should feel like a real operating layer: who is carrying momentum, which team challenges are live, and what proof the group can point to right now.':
          'Klub a komunita mají fungovat jako skutečná provozní vrstva: kdo táhne, které týmové výzvy právě běží a čím se skupina může hned teď prokázat.',
      'Coach Consultation': 'Konzultace s trenérem',
      'Coach Week': 'Trenérský týden',
      'Coach checkpoints': 'Kontrolní body trenéra',
      'Coach contradiction check': 'Kontrola rozporů v radách kouče',
      'Coach debrief': 'Rozbor od trenéra',
      'Coach decision digest': 'Souhrn trenérských rozhodnutí',
      'Coach horizon execution': 'Plnění trenérského horizontu',
      'Coach lessons': 'Lekce od trenéra',
      'Coach notes': 'Poznámky trenéra',
      'Coach operating mode': 'Provozní režim kouče',
      'Coach precision is only as strong as the signals feeding it. This audit shows what the engine can trust and what is still blurring decisions.':
          'Přesnost kouče je jen tak dobrá jako signály, které ho živí. Tenhle audit ukazuje, čemu může engine věřit a co pořád rozmazává rozhodnutí.',
      'Coach quick commands': 'Rychlé příkazy trenéra',
      'Coach shortcuts': 'Zkratky kouče',
      'Coach signal': 'Signál trenéra',
      'Coach snapshot': 'Trenérský souhrn',
      'Coach transparency': 'Transparentnost trenéra',
      'Coach trust summary': 'Shrnutí důvěry v trenéra',
      'Coach week': 'Koučův týden',
      'Coach week outlook': 'Trenérův výhled na týden',
      'Complete rest. Keep the day psychologically easy too.':
          'Úplný odpočinek. Ať je ten den lehký i psychicky.',
      'Complete workouts to earn XP, then invest it in Game Mode.':
          'Dokonči tréninky, získej XP a pak je investuj v Game Mode.',
      'Complete your onboarding setup or pair Strava in settings to generate your daily plan.':
          'Dokonči úvodní nastavení nebo připoj Stravu v nastavení, ať ti vygenerujeme denní plán.',
      'Compliance forecast': 'Předpověď dodržování plánu',
      'Confidence': 'Spolehlivost',
      'Confidence Decay Radar': 'Radar rozpadu spolehlivosti',
      'Confidence pulse': 'Puls důvěry',
      'Connect heart rate, pace, or power streams to unlock this view.':
          'Připoj streamy tepové frekvence, tempa nebo výkonu a odemkni tento pohled.',
      'Connected data': 'Propojená data',
      'Consistency economics': 'Ekonomika konzistence',
      'Consistency rescue': 'Záchrana konzistence',
      'Contact Us': 'Kontaktuj nás',
      'Continue Season': 'Pokračovat v sezóně',
      'Contribute Work': 'Přispět prací',
      'Control tower': 'Řídicí věž',
      'Cost of aggression': 'Cena agresivity',
      'Create a new ladder and start tracking what unlocks each next tier.':
          'Vytvoř nový žebříček a začni sledovat, co odemyká každý další stupeň.',
      'Current coach horizon': 'Aktuální horizont trenéra',
      'Current tier progress': 'Postup v aktuálním stupni',
      'Cycle Command Center': 'Řídicí centrum cyklu',
      'Cycle awareness should change the plan, not just the calendar.':
          'Znalost cyklu má měnit plán, ne jenom kalendář.',
      'Cycle structure': 'Struktura cyklu',
      'DAILY CORE': 'DENNÍ ZÁKLAD',
      'DECISION SUPPORT ENGINE': 'SYSTÉM PODPORY ROZHODOVÁNÍ',
      'DECOUPLING HR vs. PACE CURVE': 'ROZPOJENÍ: KŘIVKA HR vs. TEMPO',
      'DECOUPLING INDEX (PW:HR)': 'INDEX DECOUPLINGU (PW:HR)',
      'DEMO': 'DEMO',
      'DNA Bio-Hacking Portal': 'Portál pro bio-hacking DNA',
      'DRIFT SINCE YESTERDAY': 'ODCHYLKA OD VČEREJŠKA',
      'Daily Core': 'Denní základ',
      'Daily Duel': 'Denní duel',
      'Daily Recovery Cockpit': 'Denní přehled regenerace',
      'Daily and weekly challenges should feel like a live mission board, not a passive checklist. This is where return pressure stays visible between meets.':
          'Denní a týdenní výzvy mají působit jako živá nástěnka misí, ne jako pasivní seznam úkolů. Právě tady zůstává mezi závody vidět tlak na návrat.',
      'Daily coach call': 'Denní rozhodnutí kouče',
      'Daily protocols & timing': 'Denní protokoly & načasování',
      'Daily recovery cockpit': 'Přehled regenerace',
      'Data Storage and Security': 'Ukládání dat a zabezpečení',
      'Data and Accuracy': 'Data a přesnost',
      'Data quality audit': 'Audit kvality dat',
      'Date': 'Datum',
      'Day Planner': 'Plánovač dne',
      'Day card sharing was dismissed.': 'Sdílení denní karty bylo zrušeno.',
      'Day mission': 'Mise dne',
      'Decide how much of the stack really needs to be rebuilt after a trigger fires.':
          'Rozhodni, kolik ze struktury se po spuštění triggeru opravdu musí přestavět.',
      'Decision Drift Guard': 'Hlídač odchylky rozhodnutí',
      'Decision Replay': 'Přehrání rozhodnutí',
      'Decision debt': 'Rozhodovací dluh',
      'Decision windows': 'Okna pro rozhodnutí',
      'Default': 'Výchozí',
      'Degraded Runtime Reached': 'Dosažen omezený režim běhu',
      'Delete Record': 'Smazat záznam',
      'Delete Session': 'Smazat trénink',
      'Description': 'Popis',
      'Description of Service': 'Popis služby',
      'Development Tracks': 'Směry rozvoje',
      'Discard': 'Zahodit',
      'Discard recording?': 'Zahodit záznam?',
      'Disciplines': 'Disciplíny',
      'Distribution': 'Rozložení',
      'Drag to simulate a training stress score (TSS) and see how it impacts your future fatigue and form.':
          'Tažením nasimuluj tréninkovou zátěž (TSS) a uvidíš, jak ovlivní tvoji budoucí únavu a formu.',
      'Durability watch': 'Sledování odolnosti',
      'ELITE TIMING ARCHITECTURE': 'ELITNÍ ARCHITEKTURA ČASOVÁNÍ',
      'ENTER RACE': 'VSTOUPIT DO ZÁVODU',
      'EVENT SCHEDULE': 'PROGRAM ZÁVODŮ',
      'EXPORT TO REELS / STORIES': 'EXPORTOVAT DO REELS / STORIES',
      'Each card should answer one question fast: is this venue worth another check, and why now?':
          'Každá karta má rychle odpovědět na jednu otázku: stojí tohle místo za další kontrolu, a proč právě teď?',
      'Each phase has a job, and most wasted weeks come from drifting away from that job without noticing.':
          'Každá fáze má svůj úkol a většina promarněných týdnů vzniká tím, že se od něj nepozorovaně odchýlíš.',
      'Edit Equipment': 'Upravit vybavení',
      'Edit Name': 'Upravit jméno',
      'Educational content only. For medical conditions, eating disorders, or persistent symptoms (fatigue, injuries, GI issues), involve a qualified clinician or sports dietitian.':
          'Pouze vzdělávací obsah. Při zdravotních potížích, poruchách příjmu potravy nebo přetrvávajících příznacích (únava, zranění, trávicí obtíže) se obrať na kvalifikovaného lékaře nebo sportovního dietologa.',
      'Elevation': 'Převýšení',
      'Elevation Profile': 'Výškový profil',
      'Enter Stadium': 'Vstoupit na stadion',
      'Enter the virtual world': 'Vstup do virtuálního světa',
      'Enter world': 'Vstoupit do světa',
      'Equipment Intelligence': 'Analytika vybavení',
      'Equipment Performance Hub': 'Centrum výkonu vybavení',
      'Equipment intelligence is right below in this profile flow.':
          'Analýza vybavení je hned níž v tomto profilu.',
      'Evening': 'Večer',
      'Event proximity pressure': 'Tlak blížícího se závodu',
      'Event spotlight': 'Disciplína pod lupou',
      'Every category now includes scanning, database search, favorites, recent history, library quick-adds and full recipe creation.':
          'Každá kategorie teď zvládá skenování, vyhledávání v databázi, oblíbené, nedávnou historii, rychlé přidání z knihovny i plné vytváření receptů.',
      'Every linked run and ride now feeds mileage directly into your shoes and bikes.':
          'Každý propojený běh i jízda teď připisují kilometry přímo tvým botám a kolům.',
      'Evidence Sufficiency Gate': 'Práh dostatečnosti důkazů',
      'Execution checkpoints': 'Kontrolní body provedení',
      'Execution robustness': 'Robustnost provedení',
      'Execution simplicity': 'Jednoduchost provedení',
      'Explore Network Map': 'Prozkoumat mapu sítě',
      'Explore insights, game and labs by switching app modes below.':
          'Přepínáním režimů aplikace níž prozkoumáš přehledy, hru i laboratoře.',
      'Explore the interconnectivity of all 112+ modules, training logs, biological signals, and game elements in an interactive 2D orbital network.':
          'Prozkoumej propojení všech 112+ modulů, tréninkových záznamů, biologických signálů a herních prvků v interaktivní 2D orbitální síti.',
      'Export the current coach horizon to calendar to unlock execution scoring, post-workout reviews, and debrief quality.':
          'Exportuj aktuální trenérský horizont do kalendáře a odemkneš hodnocení provedení, rozbory po tréninku a kvalitu debriefingu.',
      'FLOW SPECTROGRAM': 'SPEKTROGRAM FLOW',
      'F_max (Sarcomere)': 'F_max (sarkomera)',
      'Failure mode radar': 'Radar možných selhání',
      'Fallback options': 'Náhradní varianty',
      'Fantasy board is full. Remove one ticket before adding another.':
          'Fantasy tabule je plná. Než přidáš další tiket, jeden odeber.',
      'Fetching nutrition data...': 'Načítám data o výživě...',
      'Filter lane': 'Pruh filtrů',
      'First-week dashboard focus': 'Fokus přehledu v prvním týdnu',
      'Focus ladder': 'Žebříček zaměření',
      'Followed athletes should create quick reasons to return. This rail surfaces the strongest and freshest signals from the names you already care about.':
          'Sledovaní atleti ti mají dávat rychlý důvod se vrátit. Tenhle pás vytahuje nejsilnější a nejčerstvější signály od jmen, na kterých ti záleží.',
      'Forge mission': 'Vytvořit misi',
      'Forged a new shared mission for this week.':
          'Vykována nová společná mise na tento týden.',
      'Free XP at a glance': 'XP zdarma na jeden pohled',
      'Freshness budget': 'Rozpočet čerstvosti',
      'Freshness is a resource. The coach should show where it needs to be protected and where it is most likely to leak away.':
          'Čerstvost je zdroj. Kouč má ukázat, kde ji chránit a kde nejspíš uteče.',
      'Friction map': 'Mapa tření',
      'Fuel Command Brief': 'Velitelský brífink výživy',
      'Fuel that explains performance, not just calories.':
          'Palivo, které vysvětluje výkon, ne jen kalorie.',
      'Fueling intervention': 'Zásah do doplňování energie',
      'Functional Age': 'Funkční věk',
      'GAMEDAY PROTOCOL': 'PROTOKOL PRO ZÁVODNÍ DEN',
      'GAP Slope Pacing': 'GAP tempo podle sklonu',
      '3D ELEVATION GAP PACE SIMULATOR': '3D ELEVAČNÍ SIMULÁTOR GAP TEMPA',
      '3D ELEVATION PROFILE TRAJECTORY': '3D TRAJEKTORIE VÝŠKOVÉHO PROFILU',
      'GRADE AND PACE CONTROL': 'ŘÍZENÍ SKLONU KOPCE A TEMPA',
      'Incline / Decline (%)': 'Sklon stoupání / klesání (%)',
      'Target flat road pace': 'Cílové tempo na rovině',
      'Equivalent GAP Pace': 'Ekvivalentní GAP tempo',
      'Pace after grade correction': 'Tempo po korekci zátěže',
      'Metabolic Cost': 'Metabolická náročnost',
      'Relative to flat': 'Porovnání s rovinou',
      'ELEVATION RUNNING AI GUIDE': 'KOPCOVÝ AI BIOMECHANICKÝ PRŮVODCE',
      'GLITCH BOSS DETEKCE': 'DETEKCE GLITCH BOSSE',
      'Gallery': 'Galerie',
      'Game upgrades now show up alongside workouts and badges.':
          'Herní vylepšení se teď zobrazují vedle tréninků a odznaků.',
      'Gear': 'Vybavení',
      'Global Standings': 'Globální pořadí',
      'Glucose command': 'Řízení glukózy',
      'Goal pressure alignment': 'Sladění tlaku na cíl',
      'Golden first reward': 'Zlatá první odměna',
      'Google sign-in could not be completed.':
          'Přihlášení přes Google se nepodařilo dokončit.',
      'Governing Law': 'Rozhodné právo',
      'Guardrails': 'Mantinely',
      'Gut Training Protocol': 'Protokol tréninku střev',
      'HEAT': 'ROZBĚH',
      'HRV Biofeedback Coach': 'HRV biofeedback kouč',
      'Healthspan-inspired estimate using the data currently available in the app, not a medical or vendor-authenticated age model.':
          'Odhad inspirovaný konceptem healthspan z dat, která jsou teď v aplikaci k dispozici, ne lékařský ani dodavatelem ověřený model věku.',
      'Hours': 'Hodiny',
      'How We Use Your Information': 'Jak používáme tvoje údaje',
      'How the recovery score is being built from the health-store data today.':
          'Jak se dnes skóre regenerace skládá z dat ze zdravotního úložiště.',
      'INSIGHTS & COACHING': 'POZNATKY & KOUČINK',
      'Identity, recovery, and performance are grouped here first so the profile reads like a dashboard instead of a long archive.':
          'Identita, regenerace a výkon jsou tady pohromadě nahoře, aby se profil četl jako přehled, a ne jako dlouhý archiv.',
      'If the day does not feel the way the plan expected, these are the next safest decisions.':
          'Když den nevychází tak, jak plán počítal, tohle jsou nejbezpečnější další rozhodnutí.',
      'If you have any questions about these Terms of Service, please contact us through the app or email us at support@runcyra.com.':
          'Pokud máš k těmto Podmínkám služby jakékoli otázky, kontaktuj nás v aplikaci nebo nám napiš na support@runcyra.com.',
      'If you have any questions about this Privacy Policy, please contact us through the app or email us at support@runcyra.com.':
          'Pokud máš jakékoli dotazy k těmto zásadám ochrany osobních údajů, kontaktuj nás prosím v aplikaci nebo e-mailem na support@runcyra.com.',
      'If-then rules': 'Pravidla když–tak',
      'Illness flag': 'Příznak nemoci',
      'Impact Lab': 'Laboratoř dopadů',
      'Import Activities': 'Importovat aktivity',
      'Improve': 'Vylepšit',
      'Information We Collect': 'Údaje, které shromažďujeme',
      'Injury-sensitive mode': 'Režim citlivý na zranění',
      'Intake Recommendation': 'Doporučený příjem',
      'Intellectual Property': 'Duševní vlastnictví',
      'Intensity distribution': 'Rozložení intenzity',
      'Intensity ladder': 'Žebříček intenzity',
      'Introduction': 'Úvod',
      'Keep': 'Ponechat',
      'Keep Building': 'Stavět dál',
      'Key Concepts': 'Klíčové pojmy',
      'Key session map': 'Mapa klíčových tréninků',
      'Know whether there is enough evidence to act, not just enough confidence to sound smart.':
          'Poznej, jestli máš dost důkazů, abys jednal, ne jen dost sebejistoty, abys zněl chytře.',
      'LANE': 'DRÁHA',
      'LEVEL UP': 'NOVÁ ÚROVEŇ',
      'LIVE HEATMAP': 'ŽIVÁ HEATMAPA',
      'Lanes & Signals': 'Dráhy & signály',
      'Last updated: April 2026': 'Poslední aktualizace: duben 2026',
      'Launch': 'Spustit',
      'Launch Selected Zone': 'Spustit vybranou zónu',
      'Let proven wins tilt the next recommendation before theory does.':
          'Ať další doporučení ovlivní dřív ověřená vítězství než teorie.',
      'Level A Supplement Library': 'Knihovna doplňků úrovně A',
      'Limitation of Liability': 'Omezení odpovědnosti',
      'Live Audio Coach': 'Živý hlasový trenér',
      'Live Campus Feed': 'Živý feed kampusu',
      'Load Diagnostics': 'Diagnostika zátěže',
      'Load distribution': 'Rozložení zátěže',
      'Load honesty': 'Poctivost zátěže',
      'Location permissions are denied.': 'Přístup k poloze byl zamítnut.',
      'Location permissions are permanently denied.':
          'Přístup k poloze je trvale zamítnutý.',
      'Location services are disabled.': 'Služby polohy jsou vypnuté.',
      'Log': 'Zapsat',
      'Log Activity': 'Zaznamenat aktivitu',
      'Log what actually happened so the coach can judge execution quality and adapt the next week more intelligently.':
          'Zapiš, co se doopravdy stalo, aby kouč mohl posoudit kvalitu provedení a chytřeji upravit další týden.',
      'Longest': 'Nejdelší',
      'MICROLEARNING': 'MIKROUČENÍ',
      'MULTI-SOURCE SENSOR FUSION ENGINE': 'JÁDRO FÚZE DAT Z VÍCE SENZORŮ',
      'Macro Balance': 'Bilance makroživin',
      'Main contributors': 'Hlavní faktory',
      'Manual': 'Ručně',
      'Map Conquest': 'Dobývání mapy',
      'Map conquest contribution': 'Příspěvek k dobývání mapy',
      'Map conquest season': 'Sezóna dobývání mapy',
      'Map the exact events that should invalidate the current recommendation next.':
          'Zmapuj přesně ty události, které mají jako další zneplatnit aktuální doporučení.',
      'Meet Calendar': 'Kalendář závodů',
      'Meet Radar': 'Radar závodů',
      'Meet Radar turns raw leaderboard rows into a quick venue briefing so the athletics tab feels alive, recent, and worth reopening.':
          'Meet Radar mění holé řádky výsledkové listiny v rychlý briefing z místa závodu, takže atletická záložka působí živě, aktuálně a stojí za to ji otevřít znovu.',
      'Micro-cycle verdict': 'Verdikt mikrocyklu',
      'Micronutrient Optimization': 'Optimalizace mikroživin',
      'Mileage, usage frequency, and sport split are calculated from your linked activities.':
          'Nájezd, četnost používání a rozdělení podle sportů se počítají z tvých propojených aktivit.',
      'Minimum effective week': 'Minimální účinný týden',
      'Minutes': 'Minuty',
      'Mission Board': 'Nástěnka misí',
      'Mission Pressure': 'Tlak mise',
      'Momentum board': 'Přehled momenta',
      'Morning': 'Ráno',
      'Multiplayer Readiness': 'Připravenost na multiplayer',
      'News Watchlist': 'Sledované novinky',
      'Next best actions': 'Další nejlepší kroky',
      'Next check': 'Další kontrola',
      'Next move': 'Další krok',
      'Nic': 'Nic',
      'No Free XP claim yet today. Your first reward will appear here as a glowing bar and in the feed below.':
          'Dnes ještě nemáš vyzvednuté žádné XP zdarma. První odměna se ti objeví tady jako svítící pruh a taky ve feedu níž.',
      'No activities yet.': 'Zatím žádné aktivity.',
      'No activity stream available yet':
          'Zatím není k dispozici žádný stream aktivit',
      'No articles match the current filters.':
          'Aktuálním filtrům neodpovídají žádné články.',
      'No data found for these filters.': 'Pro tyto filtry nejsou žádná data.',
      'No equipment': 'Žádné vybavení',
      'No fantasy tickets drafted yet. Start with one leader and one watchlist-backed athlete so the board has both safety and tension.':
          'Zatím sis nesestavil žádný fantasy tiket. Začni jedním lídrem a jedním atletem ze sledovaných, ať má nástěnka jistotu i napětí.',
      'No hard work planned today. Keep movement easy and let recovery do the real work.':
          'Na dnešek není v plánu žádná tvrdá práce. Drž pohyb v lehkém tempu a nech pracovat regeneraci.',
      'No linked activities yet. Once you select this equipment in workouts, kilometers will start accumulating here automatically.':
          'Zatím žádné propojené aktivity. Jakmile toto vybavení vybereš v tréninku, kilometry se tu začnou načítat automaticky.',
      'No live leaderboard payload yet': 'Zatím žádná živá data žebříčku',
      'No meets matching filters found.':
          'Nenašly se žádné závody odpovídající filtrům.',
      'No multiplayer rows yet': 'Zatím žádné záznamy z multiplayeru',
      'No result yet': 'Zatím žádný výsledek',
      'No rivals yet — complete your first meet.':
          'Zatím žádní soupeři — dokonči svůj první závod.',
      'No route found in the imported file':
          'V importovaném souboru nebyla nalezena žádná trasa',
      'No saved watchlist yet': 'Zatím žádný uložený seznam sledovaných',
      'No sessions': 'Žádné tréninky',
      'No supplements logged for today':
          'Pro dnešek nejsou zapsané žádné doplňky',
      'No upcoming planned workout is available to update.':
          'Není k dispozici žádný nadcházející naplánovaný trénink k úpravě.',
      'No zone data available': 'Nejsou dostupná data o zónách',
      'Not enough valid running data yet':
          'Zatím není dost platných běžeckých dat',
      'Numbers to Remember': 'Čísla, která si zapamatuj',
      'Nutrition Command Center': 'Přehled výživy',
      'Nutrition Dashboard': 'Přehled výživy',
      'Nutrition Tools': 'Nástroje výživy',
      'Calculators, meal targets, and nutrition insights':
          'Kalkulačky, cíle jídel a poznatky o výživě',
      'Performance Nutrition Guide': 'Průvodce sportovní výživou',
      'Performance Dark Theme': 'Tmavý režim výkonu',
      'Standard Dark Theme': 'Standardní tmavý režim',
      'Daily Fueling & Hydration': 'Denní výživa a hydratace',
      'Glucose & Glycemic Response': 'Glukóza a glykemická odezva',
      'Glycemic Response & Stability': 'Glykemická odezva a stabilita',
      'Nutrition saved and added to Library!':
          'Výživa uložena a přidána do Knihovny!',
      'Obnovit': 'Obnovit',
      'Official first': 'Nejdřív oficiální',
      'One enclosed campus with a visible outer ring, active interior zones and seamless transitions.':
          'Jeden uzavřený kampus s viditelným vnějším prstencem, aktivními vnitřními zónami a plynulými přechody.',
      'One month view for training, streak continuity, and support signals in the same rhythm.':
          'Měsíční pohled na trénink, kontinuitu série a podpůrné signály ve stejném rytmu.',
      'Open Athletics': 'Otevřít atletiku',
      'Open Event Hub': 'Otevřít centrum závodů',
      'Open Game': 'Otevřít hru',
      'Open Info': 'Otevřít info',
      'Open Lab': 'Otevřít laboratoř',
      'Open Meet Radar': 'Otevřít radar závodů',
      'Open Newsroom': 'Otevřít newsroom',
      'Open Rivals': 'Otevřít rivaly',
      'Open academy': 'Otevřít akademii',
      'Open action window': 'Otevřít okno akce',
      'Open adaptive alert routing': 'Otevřít adaptivní směrování upozornění',
      'Open adaptive alerts': 'Otevřít adaptivní upozornění',
      'Open adaptive setup': 'Otevřít adaptivní nastavení',
      'Open add meal': 'Otevřít přidání jídla',
      'Open athlete': 'Otevřít atleta',
      'Open athletics': 'Otevřít atletiku',
      'Open autopilot day': 'Otevřít den v autopilotu',
      'Open barcode': 'Otevřít čárový kód',
      'Open calendar': 'Otevřít kalendář',
      'Open challenge forge': 'Otevřít kovárnu výzev',
      'Open challenges': 'Otevřít výzvy',
      'Open coach ops': 'Otevřít trenérské operace',
      'Open coach week': 'Otevřít trenérský týden',
      'Open commerce command': 'Otevřít velín obchodu',
      'Open completion loop': 'Otevřít smyčku dokončení',
      'Open confidence decay radar': 'Otevřít radar poklesu jistoty',
      'Open confidence envelope': 'Otevřít pásmo spolehlivosti',
      'Open confidence preservation': 'Otevřít zachování spolehlivosti',
      'Open confidence recovery ETA': 'Otevřít ETA obnovy důvěry',
      'Open conquest map': 'Otevřít mapu dobývání',
      'Open cookbook': 'Otevřít kuchařku',
      'Open counterfactual coach': 'Otevřít kontrafaktuálního trenéra',
      'Open creator mode': 'Otevřít režim tvůrce',
      'Open data truth': 'Otevřít pravdu o datech',
      'Open day planner': 'Otevřít plánovač dne',
      'Open decision drift guard': 'Otevřít hlídač driftu rozhodování',
      'Open decision replay': 'Otevřít replay rozhodnutí',
      'Open decision validity horizon': 'Otevřít horizont platnosti rozhodnutí',
      'Open evidence sufficiency': 'Otevřít dostatečnost důkazů',
      'Open execution dose': 'Otevřít dávku provedení',
      'Open experiment sprint': 'Otevřít experimentální sprint',
      'Open fallback mode': 'Otevřít záložní režim',
      'Open fantasy': 'Otevřít fantasy',
      'Open full readout': 'Otevřít kompletní přehled',
      'Open game': 'Otevřít hru',
      'Open game world': 'Otevřít herní svět',
      'Open health vault': 'Otevřít trezor zdraví',
      'Open intake calculator': 'Otevřít kalkulačku příjmu',
      'Open intervention impact': 'Otevřít dopad intervencí',
      'Open intervention memory': 'Otevřít paměť intervencí',
      'Open intervention queue': 'Otevřít frontu zásahů',
      'Open journey': 'Otevřít cestu',
      'Open leaderboard': 'Otevřít žebříček',
      'Open module': 'Otevřít modul',
      'Open news watchlist': 'Otevřít sledované novinky',
      'Open newsroom': 'Otevřít zpravodajství',
      'Open nutrition log': 'Otevřít deník výživy',
      'Open nutrition tips': 'Otevřít tipy k výživě',
      'Open outcome timeline': 'Otevřít časovou osu výsledků',
      'Open payback planner': 'Otevřít plánovač návratnosti',
      'Open plan acknowledgment': 'Otevřít potvrzení plánu',
      'Open pressure relief proof': 'Otevřít důkaz o uvolnění tlaku',
      'Open recommendation weighting': 'Otevřít vážení doporučení',
      'Open recovery budget': 'Otevřít rozpočet regenerace',
      'Open recovery debt ledger': 'Otevřít knihu regeneračního dluhu',
      'Open recovery delta proof': 'Otevřít důkaz rozdílu v regeneraci',
      'Open replay': 'Otevřít záznam',
      'Open resource vault': 'Otevřít trezor zdrojů',
      'Open revalidation ROI': 'Otevřít ROI revalidace',
      'Open revalidation cascade': 'Otevřít kaskádu revalidace',
      'Open revalidation deferral': 'Otevřít odklad revalidace',
      'Open revalidation opportunity cost':
          'Otevřít náklady příležitosti revalidace',
      'Open revalidation payload': 'Otevřít payload revalidace',
      'Open revalidation regret': 'Otevřít lítost z revalidace',
      'Open revalidation trigger map': 'Otevřít mapu spouštěčů revalidace',
      'Open review inbox': 'Otevřít schránku ke kontrole',
      'Open rivals': 'Otevřít rivaly',
      'Open rule engine': 'Otevřít engine pravidel',
      'Open saved watchlist': 'Otevřít uložený seznam sledování',
      'Open season journey': 'Otevřít cestu sezónou',
      'Open share cards': 'Otevřít karty ke sdílení',
      'Open shop': 'Otevřít obchod',
      'Open signal acquisition': 'Otevřít sběr signálu',
      'Open signal conflict resolver': 'Otevřít řešení konfliktů signálů',
      'Open social hub': 'Otevřít sociální hub',
      'Open story': 'Otevřít příběh',
      'Open strain spend map': 'Otevřít mapu čerpání zátěže',
      'Open streak board': 'Otevřít přehled sérií',
      'Open stress cost allocator': 'Otevřít rozdělení stresových nákladů',
      'Open team mode': 'Otevřít týmový režim',
      'Open the full Performance Lab': 'Otevřít celou laboratoř výkonu',
      'Open the right action first so this section feels like momentum, not just archived effort.':
          'Otevři nejdřív tu správnou akci, ať tahle sekce působí jako rozjezd, ne jen jako archiv odvedené práce.',
      'Open training': 'Otevřít trénink',
      'Open trust arbitration': 'Otevřít arbitráž důvěry',
      'Open watchlist': 'Otevřít seznam sledovaných',
      'Open weekly autopilot': 'Otevřít týdenní autopilot',
      'Outdoor': 'Venkovní',
      'Outdoor sessions should visibly move the season map, not disappear after upload.':
          'Tréninky venku by měly viditelně pohnout mapou sezóny, ne zmizet po nahrání.',
      'Overlay Studio': 'Studio překryvů',
      'PERFORMANCE FOCUS': 'ZAMĚŘENÍ NA VÝKON',
      'PERFORMANCE NUTRITION EDUCATION': 'VZDĚLÁVÁNÍ O VÝKONNOSTNÍ VÝŽIVĚ',
      'PHASE GOAL': 'CÍL FÁZE',
      'POKLADNA FRAKCE': 'POKLADNA FRAKCE',
      'PREMIUM REWARD LOUNGE': 'PRÉMIOVÝ SALONEK ODMĚN',
      'Pain flag': 'Příznak bolesti',
      'Payback Planner': 'Plánovač splácení',
      'Pennation angle': 'Úhel opeření',
      'People you follow stay visible here, so the athletics tab becomes personal instead of generic.':
          'Lidé, které sleduješ, zůstávají vidět tady, takže se z karty atletiky stane tvoje místo, ne obecný výpis.',
      'Performance Card': 'Karta výkonu',
      'Performance Chart': 'Graf výkonnosti',
      'Performance Ladder': 'Výkonnostní žebřík',
      'Periodization Module': 'Modul periodizace',
      'Personal Records': 'Osobní rekordy',
      'Phase exit criteria': 'Kritéria pro ukončení fáze',
      'Phase fit': 'Soulad s fází',
      'Phase guardrails': 'Mantinely fáze',
      'Physiological CSA': 'Fyziologická CSA',
      'Pick the runner model that appears in the campus and in every race.':
          'Vyber model běžce, který se objeví v kampusu a v každém závodě.',
      'Plan stability': 'Stabilita plánu',
      'Point camera at the barcode': 'Namiř fotoaparát na čárový kód',
      'Pojmenuj build': 'Pojmenuj build',
      'Post-session readout': 'Výstup po tréninku',
      'Premium academy progression hub': 'Prémiové centrum postupu v akademii',
      'Price the cost of waiting too long versus refreshing too early.':
          'Vyčísli si, co tě stojí čekat příliš dlouho oproti tomu obnovit data příliš brzy.',
      'Priority race': 'Prioritní závod',
      'Priority stack': 'Žebříček priorit',
      'Pro coach roadmap': 'Roadmapa pro trenéra',
      'Profile Overview': 'Přehled profilu',
      'Profile focus rail': 'Lišta zaměření profilu',
      'Progress': 'Pokrok',
      'Progress snapshot': 'Snímek pokroku',
      'Progression timeline': 'Časová osa progrese',
      'Prove what actually works instead of collecting infinite advice.':
          'Dokaž, co doopravdy funguje, místo sbírání nekonečných rad.',
      'Quick Actions': 'Rychlé akce',
      'Quick Zone Access': 'Rychlý přístup k zónám',
      'Quick symptom logging': 'Rychlý zápis příznaků',
      'Quick take': 'Rychlé shrnutí',
      'Quick-add amount updated in Library.':
          'Množství pro rychlé přidání bylo v Knihovně upraveno.',
      'RAW GENOTYPE FILE SECURE VAULT':
          'ZABEZPEČENÝ TREZOR SUROVÝCH DAT GENOTYPU',
      'READINESS': 'PŘIPRAVENOST',
      'RECOMMENDED NEXT STEP': 'DOPORUČENÝ DALŠÍ KROK',
      'RECOMMENDED WORKOUTS': 'DOPORUČENÉ TRÉNINKY',
      'RESET': 'RESET',
      'RIVAL': 'SOUPEŘ',
      'RIVALS & RANKINGS': 'RIVALOVÉ & ŽEBŘÍČKY',
      'RUNCYRA ("we", "our", or "us") is committed to protecting your privacy. This Privacy Policy explains how we collect, use, disclose, and safeguard your information when you use our endurance fitness application.':
          'RUNCYRA ("my", "naše" nebo "nás") se zavazuje chránit tvoje soukromí. Tyto zásady ochrany osobních údajů vysvětlují, jak shromažďujeme, používáme, zpřístupňujeme a chráníme tvoje údaje, když používáš naši aplikaci pro vytrvalostní trénink.',
      'RUNCYRA is an endurance fitness tracking application that allows users to log training activities, track performance metrics, analyze workouts, and sync data with third-party services like Strava.':
          'RUNCYRA je aplikace pro sledování vytrvalostní kondice, která uživatelům umožňuje zaznamenávat tréninkové aktivity, sledovat výkonnostní metriky, analyzovat tréninky a synchronizovat data se službami třetích stran, jako je Strava.',
      'Race execution confidence': 'Jistota provedení závodu',
      'Race readiness': 'Připravenost na závod',
      'Race runway': 'Rozběh k závodu',
      'Race strategy': 'Závodní strategie',
      'Race this event to enter the ladder.':
          'Odzávoď tuhle disciplínu a dostaneš se do žebříčku.',
      'Rank Tiers': 'Stupně hodnocení',
      'Rankings are estimated from your personal bests against World Athletics reference times. Wind-assisted marks do not count.':
          'Pořadí se odhaduje z tvých osobních rekordů porovnaných s referenčními časy World Athletics. Výkony s nedovolenou podporou větru se nepočítají.',
      'Readiness Breakdown': 'Rozpad připravenosti',
      'Readiness check-in': 'Kontrola připravenosti',
      'Readiness decay risk': 'Riziko poklesu připravenosti',
      'Readiness windows': 'Okna připravenosti',
      'Real World Bridge': 'Most do reálného světa',
      'Recent XP Activity': 'Nedávná aktivita XP',
      'Recipe ingredients': 'Ingredience receptu',
      'Recommendation Weighting': 'Váhy doporučení',
      'Recommended Stacks': 'Doporučené stacky',
      'Record Activity': 'Zaznamenat aktivitu',
      'Recovery Alerts': 'Upozornění na regeneraci',
      'Recovery Debt Ledger': 'Účet regeneračního dluhu',
      'Recovery Delta Proof': 'Důkaz rozdílu v regeneraci',
      'Recovery confidence': 'Spolehlivost regenerace',
      'Recovery contour': 'Křivka regenerace',
      'Recovery ladder': 'Žebřík regenerace',
      'Recovery protocol': 'Regenerační protokol',
      'Rekordy': 'Rekordy',
      'Remove Badge': 'Odebrat odznak',
      'Remove Default': 'Zrušit výchozí',
      'Remove route': 'Odebrat trasu',
      'Replan confidence': 'Jistota přeplánování',
      'Replan watch': 'Sledování přeplánování',
      'Replay the choices, not just the score.':
          'Přehraj si znovu rozhodnutí, ne jenom výsledek.',
      'Resource allocation': 'Rozdělení zdrojů',
      'Rest or very light movement. Keep the day clean and let freshness come back.':
          'Odpočinek nebo velmi lehký pohyb. Nech den čistý a dej svěžesti čas se vrátit.',
      'Restore strong data with the smallest next steps that matter most.':
          'Vrať data do formy nejmenšími dalšími kroky, které mají největší dopad.',
      'Retire': 'Vyřadit',
      'Retire Equipment': 'Vyřadit vybavení',
      'Retry': 'Zkusit znovu',
      'Retry Connection': 'Zkusit připojení znovu',
      'Return Path': 'Trasa zpět',
      'Revalidation Opportunity Cost': 'Náklady příležitosti revalidace',
      'Revalidation Payload': 'Data revalidace',
      'Revalidation Trigger Map': 'Mapa spouštěčů revalidace',
      'Reward Station': 'Stanice odměn',
      'Reward history': 'Historie odměn',
      'Reward ladder progress': 'Postup na žebříčku odměn',
      'Rewarded AdMob ads give bonus XP and help keep the game alive. First watch is 50 XP, then five more are 10 XP each.':
          'Odměněné reklamy AdMob ti dají bonusové XP a pomáhají udržet hru naživu. První zhlédnutí je za 50 XP, dalších pět po 10 XP.',
      'Risk alerts': 'Upozornění na rizika',
      'Rival Chase': 'Hon na rivala',
      'Rival Pressure': 'Tlak soupeřů',
      'Rival Pulse': 'Puls rivalů',
      'Route': 'Trasa',
      'Route imported successfully': 'Trasa byla úspěšně importována',
      'Route overlay': 'Překryv trasy',
      'Runner identity': 'Běžecká identita',
      'SCREEN TIME': 'ČAS U OBRAZOVKY',
      'SEBRAT': 'SEBRAT',
      'SELECT DISCIPLINE': 'VYBER DISCIPLÍNU',
      'SITEMAP & BIO-NETWORK': 'MAPA STRÁNEK & BIO-SÍŤ',
      'SOVEREIGN BREATH COACH': 'SUVERÉNNÍ DECHOVÝ KOUČ',
      'START LIST': 'STARTOVNÍ LISTINA',
      'STREAK MULTIPLIER': 'NÁSOBITEL SÉRIE',
      'Safe world mode is active so the game can run without crashing while the heavy world renderer is isolated.':
          'Bezpečný režim světa je aktivní, takže hra může běžet bez pádů, dokud je náročný renderer světa izolovaný.',
      'Satellite': 'Satelitní',
      'Satellite Trails': 'Satelitní stopy',
      'Save Changes': 'Uložit změny',
      'Save Training Session': 'Uložit trénink',
      'Edit Training Session': 'Upravit trénink',
      'Add Training Session': 'Přidat trénink',
      'Please enter distance': 'Zadej vzdálenost',
      'Please enter a valid distance': 'Zadej platnou vzdálenost',
      'Please enter duration': 'Zadej dobu trvání',
      'Save check-in': 'Uložit check-in',
      'Save quick add': 'Uložit rychlé přidání',
      'Save recipe': 'Uložit recept',
      'Save review': 'Uložit hodnocení',
      'Save to Personal Library': 'Uložit do osobní knihovny',
      'Saved stories become more valuable when they are treated like a return path with editorial intent, not a list you forget after tapping bookmark.':
          'Uložené příběhy mají větší cenu, když s nimi zacházíš jako s cestou zpátky s redakčním záměrem, ne jako se seznamem, na který zapomeneš hned po klepnutí na záložku.',
      'Scan Food Barcode': 'Naskenovat čárový kód potraviny',
      'Science-Based Targets': 'Cíle podložené vědou',
      'Seamlessly transition to active virtual zones':
          'Plynule přejdi do aktivních virtuálních zón',
      'Season Journey': 'Cesta sezónou',
      'Season Objectives': 'Cíle sezóny',
      'Season context': 'Kontext sezóny',
      'Season roadmap': 'Plán sezóny',
      'Season spotlight': 'Sezóna v hledáčku',
      'Select Duration': 'Vyber délku',
      'Select a coach persona to guide you via real-time commentary.':
          'Vyber si trenérskou personu, která tě povede komentářem v reálném čase.',
      'Select activities to import': 'Vyber aktivity k importu',
      'Selected splits': 'Vybrané mezičasy',
      'Server Contract Ready': 'Serverový kontrakt připraven',
      'Serving Definition': 'Definice porce',
      'Session Focus': 'Zaměření tréninku',
      'Session cost map': 'Mapa náročnosti tréninkových jednotek',
      'Set as Default': 'Nastavit jako výchozí',
      'Share a clean spotlight card so athletics feels like a story worth passing on, not only browsing.':
          'Sdílej čistou kartu highlightu, ať atletika působí jako příběh, který stojí za to poslat dál, ne jen prolistovat.',
      'Share the daily snapshot as a compact athlete update.':
          'Sdílej denní přehled jako stručný atletický souhrn.',
      'Shareable athlete cards': 'Sdílitelné karty atleta',
      'Short signals worth your attention before you compare longer trends.':
          'Krátké signály, které stojí za pozornost dřív, než začneš porovnávat delší trendy.',
      'Short-term heat, training consistency and academy output in one cleaner block.':
          'Krátkodobá intenzita, konzistence tréninku a výstup akademie v jednom přehlednějším bloku.',
      'Show the body change only where synced evidence can back it.':
          'Změnu těla zobrazuj jen tam, kde ji podloží synchronizovaná data.',
      'Show the cost of waiting before weak confidence silently compounds.':
          'Ukaž, co stojí čekání, dřív než se slabá jistota začne tiše nabalovat.',
      'Showcase Badges': 'Vystavené odznaky',
      'Signal Acquisition Planner': 'Plánovač sběru signálů',
      'Signal Conflict Resolver': 'Řešení konfliktů signálů',
      'Signal blind spots': 'Slepá místa signálu',
      'Signals to carry forward': 'Signály, které si odnést dál',
      'Simple Mode Active': 'Jednoduchý režim je aktivní',
      'Simulate Tomorrow\\\'s Workout': 'Simulovat zítřejší trénink',
      'Sledovat reklamu (+3 starty)': 'Sledovat reklamu (+3 starty)',
      'Sleep Need': 'Potřeba spánku',
      'Sleep Timing Coach': 'Trenér načasování spánku',
      'Smart Insole Telemetry': 'Telemetrie chytré vložky',
      'Smart Scaling': 'Chytré škálování',
      'Social Hub': 'Sociální centrum',
      'Sources': 'Zdroje',
      'Split cues': 'Pokyny k mezičasům',
      'Splits': 'Mezičasy',
      'Spotlight Leader': 'Lídr ve středu pozornosti',
      'Stadium, lab and shop are all inside one interactive academy campus.':
          'Stadion, laboratoř i obchod jsou v jednom interaktivním kampusu akademie.',
      'Start Race': 'Odstartovat závod',
      'Start Recording': 'Spustit nahrávání',
      'Start saving stories in the newsroom so this becomes a genuine return path instead of a one-pass feed.':
          'Začni si ukládat články v newsroomu, ať z toho je opravdové místo, kam se vracíš, a ne jednorázový feed.',
      'Stimulus coverage': 'Pokrytí stimulů',
      'Storyline Radar': 'Radar příběhů',
      'Strain Target': 'Cílová zátěž',
      'Strategic patience': 'Strategická trpělivost',
      'Streaks with meaning': 'Série, které dávají smysl',
      'Stress balance': 'Bilance zátěže',
      'Strict low-fiber, high carb sequence (10g/kg BW) to saturate muscle glycogen stores.':
          'Přísná sekvence s nízkým obsahem vlákniny a vysokým příjmem sacharidů (10g/kg BW) pro nasycení svalových zásob glykogenu.',
      'Styl mapy': 'Styl mapy',
      'Success markers': 'Ukazatele úspěchu',
      'Supplement Routine': 'Režim doplňků',
      'Support bottleneck': 'Úzké místo podpory',
      'Support pressure': 'Tlak podpory',
      'Synced 10.0 km & 150m elevation to club.':
          'Do klubu synchronizováno 10.0 km & 150m převýšení.',
      'TOP LISTS': 'TABULKY NEJLEPŠÍCH',
      'TRAINING': 'TRÉNINK',
      'TRAINING STORY': 'PŘÍBĚH TRÉNINKU',
      'Tap + to log your first training':
          'Klepni na + a zapiš si první trénink',
      'Tap a module for a practical deep dive (key concepts, numbers to remember, and action steps).':
          'Klepni na modul a otevřeš praktický rozbor (klíčové pojmy, čísla k zapamatování a konkrétní kroky).',
      'Tap any day to open nutrition + training together':
          'Klepni na jakýkoli den a otevřeš výživu i trénink pohromadě',
      'Tap the chart to inspect each point.':
          'Klepnutím na graf si prohlédneš jednotlivé body.',
      'Taper shield': 'Štít taperu',
      'Target goals updated!': 'Cíle byly aktualizovány!',
      'Team Mode': 'Týmový režim',
      'Termination': 'Ukončení',
      'Terrain': 'Terén',
      'Thanks for the support': 'Díky za podporu',
      'The App and its original content, features, and functionality are owned by RUNCYRA and are protected by international copyright, trademark, and other intellectual property laws. You retain ownership of any data you submit to the App.':
          'Aplikace a její původní obsah, funkce a funkčnost jsou vlastnictvím RUNCYRA a jsou chráněny mezinárodními zákony o autorském právu, ochranných známkách a dalším duševním vlastnictví. Vlastnictví jakýchkoli dat, která do aplikace odešleš, zůstává tobě.',
      'The App may integrate with third-party services like Strava. Your use of these services is subject to their respective terms and privacy policies. We are not responsible for the content, practices, or availability of any third-party services.':
          'Aplikace se může propojovat se službami třetích stran, jako je Strava. Používání těchto služeb se řídí jejich vlastními podmínkami a zásadami ochrany osobních údajů. Neneseme odpovědnost za obsah, postupy ani dostupnost jakýchkoli služeb třetích stran.',
      'The App provides fitness tracking and analytics tools. While we strive to ensure data accuracy, we cannot guarantee the precision of all measurements (heart rate, pace, distance, elevation, etc.). Use the data as a reference tool, not as medical or professional advice.\\n\\nConsult with qualified professionals for training programs, health assessments, or any medical concerns.':
          'Aplikace poskytuje nástroje pro sledování kondice a analytiku. I když se snažíme o přesnost dat, nemůžeme zaručit přesnost všech měření (tepová frekvence, tempo, vzdálenost, převýšení atd.). Ber data jako referenci, ne jako lékařskou nebo odbornou radu.\\n\\nOhledně tréninkových plánů, zdravotních vyšetření nebo jakýchkoli zdravotních potíží se poraď s kvalifikovanými odborníky.',
      'The academy should feel like a season story, not a disconnected collection of stats.':
          'Akademie má působit jako příběh sezóny, ne jako roztříštěná sbírka statistik.',
      'The app and backend now agree on a leaderboard snapshot shape with `top200`, `aroundUser`, `currentUser`, live status and cut line metadata. Once the server starts sending real data, this screen will switch over without fake placeholders.':
          'Aplikace a backend se teď shodnou na tvaru snímku žebříčku s `top200`, `aroundUser`, `currentUser`, živým stavem a metadaty o postupové hranici. Jakmile server začne posílat reálná data, tahle obrazovka se přepne bez falešných zástupných hodnot.',
      'The biggest drivers versus the previous meaningful synced day.':
          'Největší faktory oproti poslednímu dni s relevantními synchronizovanými daty.',
      'The coach should make it obvious what matters most right now instead of treating every recommendation as equally urgent.':
          'Trenér má jasně ukázat, na čem teď nejvíc záleží, místo aby bral každé doporučení jako stejně naléhavé.',
      'The coach should show what it knows, what it is inferring, and what would make the decision sharper.':
          'Trenér má ukázat, co ví, co odhaduje a co by rozhodnutí zpřesnilo.',
      'The combination of your cumulative recovery budget and training maturity indicates that focusing on consistency today yields the greatest long-term endurance adaptation.':
          'Kombinace tvého kumulativního rozpočtu regenerace a tréninkové vyzrálosti ukazuje, že dnešní zaměření na konzistenci přinese největší dlouhodobou vytrvalostní adaptaci.',
      'The current activity will be lost and not saved to training log.':
          'Aktuální aktivita bude ztracena a neuloží se do tréninkového deníku.',
      'The dashboard is connected, but it still needs a few usable Apple Health samples before today can be scored well.':
          'Přehled je připojený, ale potřebuje ještě pár použitelných vzorků z Apple Health, aby šel dnešek pořádně ohodnotit.',
      'The fastest reason to come back tomorrow is a rival who is still just ahead of you.':
          'Nejrychlejší důvod vrátit se zítra je rival, který je pořád jen kousek před tebou.',
      'The game becomes stickier when today\\\'s season objectives are explicit instead of hidden inside scattered numbers.':
          'Hra víc drží, když jsou dnešní cíle sezony jasně vyslovené, a ne schované v rozházených číslech.',
      'The most common fuel actions should be one tap away, not hidden behind scrolling and category choices.':
          'Nejčastější akce kolem paliva mají být na jedno ťuknutí, ne schované za scrollováním a výběrem kategorií.',
      'The point of this board is not generic sharing. It gives the athlete a short list of outputs that already have narrative tension, useful proof, and a next move.':
          'Smysl téhle nástěnky není obecné sdílení. Dává atletovi krátký seznam výstupů, které už mají příběhové napětí, použitelný důkaz a další krok.',
      'The profile should introduce the athlete system in four simple lanes before exposing the full archive.':
          'Profil by měl představit systém atleta ve čtyřech jednoduchých dráhách, než odhalí celý archiv.',
      'The watchlist should show the strongest and freshest signals from the names you already care about, not ask you to rediscover them in the full rankings every time.':
          'Seznam sledovaných má ukazovat nejsilnější a nejčerstvější signály u jmen, která tě už zajímají, ne tě nutit hledat je pokaždé znovu v celém žebříčku.',
      'These Terms shall be governed by and construed in accordance with applicable laws, without regard to its conflict of law provisions.':
          'Tyto podmínky se řídí platnými právními předpisy a v souladu s nimi se i vykládají, bez ohledu na jejich kolizní ustanovení.',
      'These are simple default rules the athlete can follow without negotiating every situation from scratch.':
          'Tohle jsou jednoduchá výchozí pravidla, která atlet může dodržovat, aniž by každou situaci řešil od nuly.',
      'These are the highest-leverage inputs to improve coach accuracy next, not just more data for the sake of data.':
          'Tohle jsou vstupy s největším dopadem na přesnost kouče, ne jen další data kvůli datům.',
      'These are the highest-value next moves right now, not the longest possible to-do list.':
          'Tohle jsou právě teď nejcennější další kroky, ne co nejdelší seznam úkolů.',
      'These are the missing anchors that still limit how precise the coach can be about performance and progression.':
          'Tohle jsou chybějící kotvy, které zatím omezují, jak přesný může trenér být ohledně výkonu a progrese.',
      'These are the moments in the week where small decisions have outsized consequences.':
          'Tohle jsou momenty v týdnu, kdy malá rozhodnutí mají nepoměrně velké následky.',
      'These are the next places where the coach sees real upside, without pretending every improvement has to come from adding more training.':
          'Tohle jsou další místa, kde trenér vidí reálný přínos, aniž by předstíral, že každé zlepšení musí přijít z přidání dalšího tréninku.',
      'These are the places where the coach still does not see clearly enough and has to infer more than ideal.':
          'Tady kouč pořád nevidí dost jasně a musí odhadovat víc, než by bylo ideální.',
      'These are the places where the week is most likely to lose value inside real life, not just inside the training theory.':
          'Tohle jsou místa, kde týden nejspíš ztratí hodnotu v reálném životě, ne jen v tréninkové teorii.',
      'These are the sessions or decision points carrying the biggest cost in the week, so the user knows what deserves protection.':
          'Tohle jsou tréninky nebo rozhodovací body, které v týdnu stojí nejvíc, takže uživatel ví, co si zaslouží ochranu.',
      'These are the sessions that actually carry the week. Everything else should support them instead of competing with them.':
          'Tohle jsou tréninky, které skutečně nesou celý týden. Všechno ostatní jim má sloužit, ne s nimi soupeřit.',
      'These are the signs that the week is actually working, plus the traps that usually make it look productive while leaking value.':
          'Tohle jsou signály, že týden opravdu funguje, plus pasti, kvůli kterým sice vypadá produktivně, ale uniká z něj hodnota.',
      'These are the small repeated actions that make the plan more likely to work in real life.':
          'Tohle jsou ty malé opakované kroky, díky kterým plán spíš vyjde i v reálu.',
      'These are the things most likely to reduce the value of the block if they are ignored.':
          'Tohle jsou věci, které nejspíš sníží hodnotu bloku, pokud je budeš ignorovat.',
      'These are the windows in the week where readiness should either be protected, restored, or spent carefully.':
          'Tohle jsou okna v týdnu, kde je potřeba připravenost buď chránit, obnovit, nebo obezřetně utratit.',
      'These live values now drive the actual game loop in the Game tab.':
          'Tyhle živé hodnoty teď řídí skutečnou herní smyčku v záložce Hra.',
      'These rules make the coach easier to use under pressure, because the response is already decided before the moment gets noisy.':
          'Tahle pravidla usnadňují používání kouče pod tlakem, protože reakce je rozhodnutá dřív, než se situace zamotá.',
      'Third-Party Integrations': 'Integrace třetích stran',
      'Third-Party Services': 'Služby třetích stran',
      'This is a preview only — your logged numbers above stay untouched.':
          'Tohle je jen náhled — tvoje zapsaná čísla výše zůstávají nedotčená.',
      'This is the capability map that takes the product from a good planner to a real performance coach.':
          'Tohle je mapa schopností, která posune produkt z dobrého plánovače na skutečného výkonnostního trenéra.',
      'This is the editorial layer behind the list.':
          'Tohle je redakční vrstva za tím seznamem.',
      'This is the main athletics destination.':
          'Tohle je hlavní atletická sekce.',
      'This is where athletics stops being generic and starts feeling like your own return loop.':
          'Tady přestává být atletika obecná a začíná působit jako tvoje vlastní návratová smyčka.',
      'This is where the coach decides whether the week should be protected, trimmed, or structurally rebuilt.':
          'Tady se trenér rozhoduje, jestli týden ochránit, seškrtat, nebo strukturálně přestavět.',
      'This is where the coach judges how the current 7-day horizon was actually absorbed, not just how it looked on paper.':
          'Tady trenér posuzuje, jak byl současný 7denní horizont doopravdy vstřebán, ne jen jak vypadal na papíře.',
      'This is your personal newsroom queue, not just a bookmark pile.':
          'Tohle je tvoje osobní fronta v newsroomu, ne jen hromada záložek.',
      'This profile stays focused on the essentials first: identity, recovery, and the next practical lane. Deep diagnostics and command surfaces are still here, but only after you explicitly open them.':
          'Tenhle profil drží nejdřív to podstatné: identitu, regeneraci a další praktický krok. Hluboká diagnostika a ovládací plochy tu pořád jsou, ale až když si je sám otevřeš.',
      'This ring is meant to make the trend readable in one glance first, then explain the number on tap.':
          'Tenhle prstenec má nejdřív udělat trend čitelný na jeden pohled a po ťuknutí teprve vysvětlit číslo.',
      'This section hit a snag.\\nTry again in a moment.':
          'Tahle sekce narazila na problém.\\nZa chvíli to zkus znovu.',
      'This sheet merges both worlds for the same day, so you can review food and workouts side by side.':
          'Tenhle přehled spojuje oba světy pro stejný den, takže si můžeš jídlo a tréninky projít vedle sebe.',
      'This will permanently delete this training session.':
          'Tento trénink se trvale smaže.',
      'Timing windows': 'Časová okna',
      'Tip: in Apple Health allow Sleep, Steps, Resting Heart Rate, HRV and Workouts. Then come back here and refresh.':
          'Tip: v Apple Health povol Spánek, Kroky, Klidovou tepovou frekvenci, HRV a Tréninky. Pak se sem vrať a obnov data.',
      'To the maximum extent permitted by law, RUNCYRA shall not be liable for any indirect, incidental, special, consequential, or punitive damages, or any loss of profits or revenues, or loss of data arising out of your use or inability to use the App.':
          'V maximálním rozsahu povoleném zákonem neodpovídá RUNCYRA za žádné nepřímé, náhodné, zvláštní, následné ani sankční škody, ani za jakoukoli ztrátu zisku či příjmů nebo ztrátu dat vzniklou z tvého používání aplikace nebo z nemožnosti ji používat.',
      'To use certain features of the App, you may need to create an account. You are responsible for:\\n\\n• Maintaining the confidentiality of your login credentials\\n• All activities that occur under your account\\n• Notifying us immediately of any unauthorized use\\n\\nWe reserve the right to suspend or terminate accounts that violate these terms.':
          'Abys mohl používat některé funkce aplikace, může být potřeba vytvořit si účet. Odpovídáš za:\\n\\n• Zachování důvěrnosti svých přihlašovacích údajů\\n• Veškerou aktivitu, ke které pod tvým účtem dojde\\n• Okamžité nahlášení jakéhokoli neoprávněného použití\\n\\nVyhrazujeme si právo pozastavit nebo zrušit účty, které tyto podmínky porušují.',
      'Today Card': 'Karta dneška',
      'Tomorrow preview': 'Náhled na zítřek',
      'Top List Board': 'Tabulka nejlepších výkonů',
      'Total': 'Celkem',
      'Track each PB, unlock a level for every discipline and instantly see what mark unlocks the next tier.':
          'Sleduj každé PB, odemkni úroveň v každé disciplíně a hned uvidíš, jaký výkon otevře další stupeň.',
      'Track meals, hydration and supplements with a much clearer day-by-day story.':
          'Sleduj jídla, pitný režim a doplňky s mnohem přehlednějším příběhem den po dni.',
      'Track what the day is borrowing from tomorrow and what is paying it back.':
          'Sleduj, co si dnešek půjčuje od zítřka a co to zase splácí.',
      'Track your physical adaptation using actual Banister fitness curves and Gabbett ACWR ratio.':
          'Sleduj svou fyzickou adaptaci pomocí skutečných Banisterových křivek fitness a Gabbettova poměru ACWR.',
      'Train, race and build your athletics career.':
          'Trénuj, závoď a buduj svou atletickou kariéru.',
      'Training Action Deck': 'Karty tréninkových akcí',
      'Training Calendar': 'Tréninkový kalendář',
      'Training Load Diagnostics': 'Diagnostika tréninkové zátěže',
      'Training Log': 'Tréninkový deník',
      'Training Pulse': 'Puls tréninku',
      'Training identity': 'Tréninková identita',
      'Training load is high (>75%). Risk of injury elevated. Consider a Recovery session.':
          'Tréninková zátěž je vysoká (>75%). Riziko zranění je zvýšené. Zvaž regenerační trénink.',
      'Traveling to start': 'Přesun na start',
      'Trend': 'Trend',
      'Try again': 'Zkusit znovu',
      'Try changing the region, source, or turning off the "official only" filter.':
          'Zkus změnit region, zdroj nebo vypnout filtr "pouze oficiální".',
      'Turn recovery debt into a concrete repayment plan.':
          'Proměň regenerační dluh v konkrétní splátkový plán.',
      'Turn the list into a quick editorial read: where the freshest marks came from, who owns the strongest venue signal, and what nation is showing up repeatedly near the top.':
          'Proměň seznam v rychlý redakční přehled: odkud přišly nejčerstvější výkony, kdo má nejsilnější signál z dějiště a který národ se opakovaně objevuje u špice.',
      'Unable to load Game Mode right now.':
          'Herní režim se teď nepodařilo načíst.',
      'Unlock badges in the Challenges tab!': 'Odemkni odznaky na kartě Výzvy!',
      'Updating biological cues...': 'Aktualizuji biologické signály...',
      'Use this for cold, fever, systemic symptoms, or feeling clearly unwell.':
          'Použij při nachlazení, horečce, celkových příznacích nebo když se zjevně necítíš dobře.',
      'Use this when there is a mechanical issue, not just normal fatigue.':
          'Použij to, když jde o mechanický problém, ne jen o běžnou únavu.',
      'User Accounts': 'Uživatelské účty',
      'Using Mifflin-St Jeor equation and athletic multipliers for precision results.':
          'Používá rovnici Mifflin-St Jeor a sportovní koeficienty pro přesné výsledky.',
      'VO2MAX ESTIMATE': 'ODHAD VO2MAX',
      'VO2 Max Estimate': 'Odhad VO2 Max',
      'Pace Zones': 'Zóny tempa',
      'Power Zones': 'Výkonnostní zóny',
      'Speed Zones': 'Rychlostní zóny',
      'Running Power Zones': 'Běžecké výkonnostní zóny',
      'Cycling Power Zones': 'Cyklistické výkonnostní zóny',
      'Equipment & Gear': 'Vybavení a boty',
      'Track mileage, wear limits, and optimal gear rotation across training sessions.':
          'Sleduj nájezd kilometrů, limity opotřebení a rotaci bot a vybavení.',
      'Linked runs and rides feed mileage directly into your shoes and bikes.':
          'Propojené běhy a jízdy automaticky přičítají kilometry k tvým botám a kolům.',
      'Sensors & Telemetry': 'Telemetrie a senzory',
      'Sensor Diagnostics': 'Diagnostika senzorů',
      'Biometric Signals Overview': 'Přehled biometrických signálů',
      'Test Sensors & Haptics': 'Otestovat senzory a haptiku',
      'Recommended Next Step': 'Doporučený další krok',
      'Connected Telemetry Sources': 'PŘIPOJENÉ ZDROJE TELEMETRIE',
      'Scanning sensor signals...': 'Probíhá diagnostický sken...',
      'Sensor diagnostics complete': 'Diagnostika senzorů dokončena',
      'Train': 'Trénovat',
      'Waiting for data': 'Čeká na data',
      'Unlocked': 'Odemčeno',
      'Required Data': 'Požadovaná data',
      'Signal Status': 'Stav signálu',
      'VYZVAT NA SOUBOJ (RIVAL PACE CHALLENGE)':
          'VYZVAT NA SOUBOJ (RIVAL PACE CHALLENGE)',
      'View all': 'Zobrazit vše',
      'Visual Directory Map': 'Vizuální mapa adresáře',
      'Vygenerovat coach week': 'Vygenerovat coach week',
      'WEEKEND CLAN RAID EVENT': 'VÍKENDOVÝ KLANOVÝ RAID EVENT',
      'WHY THIS MATTERS': 'PROČ NA TOM ZÁLEŽÍ',
      'WIND-AIDED': 'S PODPOROU VĚTRU',
      'Waiting for enough synced data':
          'Čeká se na dostatek synchronizovaných dat',
      'Waiting for signal': 'Čekání na signál',
      'Watch ads, earn XP, support the game':
          'Sleduj reklamy, získávej XP, podpoř hru',
      'Watching rewarded ads helps keep the game online, keeps updates moving and makes the free XP loop possible for everyone.':
          'Sledování odměňovaných reklam pomáhá držet hru online, posouvá aktualizace dál a umožňuje bezplatnou XP smyčku pro všechny.',
      'Watchlist Signals': 'Signály ze sledovaných',
      'We collect information you provide directly to us, such as:\\n\\n• Account information (name, email, profile picture)\\n• Training data (activities, routes, heart rate, pace, elevation)\\n• Equipment information (shoes, bikes)\\n• Personal records and achievements\\n\\nWe also collect data from connected services like Strava, including your activities and performance metrics.':
          'Shromažďujeme informace, které nám poskytneš přímo, například:\\n\\n• Údaje o účtu (jméno, e-mail, profilová fotka)\\n• Tréninková data (aktivity, trasy, tepová frekvence, tempo, převýšení)\\n• Informace o vybavení (boty, kola)\\n• Osobní rekordy a úspěchy\\n\\nShromažďujeme také data z propojených služeb, jako je Strava, včetně tvých aktivit a výkonnostních metrik.',
      'We may integrate with third-party services like Strava. These services have their own privacy policies, and we encourage you to review them. We are not responsible for the privacy practices of any third-party services.':
          'Můžeme se integrovat se službami třetích stran, jako je Strava. Tyto služby mají vlastní zásady ochrany osobních údajů a doporučujeme ti je pročíst. Za postupy ochrany soukromí u služeb třetích stran neneseme odpovědnost.',
      'We may terminate or suspend your access to the App immediately, without prior notice, for any reason, including breach of these Terms. Upon termination, your right to use the App will cease.':
          'Tvůj přístup k aplikaci můžeme okamžitě a bez předchozího upozornění ukončit nebo pozastavit, a to z jakéhokoli důvodu včetně porušení těchto podmínek. Ukončením zaniká tvoje právo aplikaci používat.',
      'We may update this Privacy Policy from time to time. We will notify you of any changes by posting the new policy in the app and updating the "Last updated" date.':
          'Tyto zásady ochrany osobních údajů můžeme čas od času aktualizovat. O všech změnách tě budeme informovat zveřejněním nových zásad v aplikaci a aktualizací data "Poslední aktualizace".',
      'We reserve the right to modify these Terms at any time. We will notify you of significant changes by posting the updated terms in the App. Your continued use of the App after such modifications constitutes your acceptance of the modified terms.':
          'Vyhrazujeme si právo tyto Podmínky kdykoli změnit. Na významné změny tě upozorníme zveřejněním aktualizovaných podmínek v Aplikaci. Pokud Aplikaci po takových změnách používáš dál, vyjadřuješ tím souhlas s upravenými podmínkami.',
      'We use the information we collect to:\\n\\n• Provide, maintain, and improve our services\\n• Track your training progress and performance\\n• Calculate training zones, streaks, and achievements\\n• Sync data with connected third-party services\\n• Send you notifications about your training\\n• Ensure data accuracy and security':
          'Shromážděné informace používáme k:\\n\\n• Poskytování, údržbě a zlepšování našich služeb\\n• Sledování tvého tréninkového pokroku a výkonu\\n• Výpočtu tréninkových zón, sérií a úspěchů\\n• Synchronizaci dat s připojenými službami třetích stran\\n• Zasílání oznámení o tvém tréninku\\n• Zajištění přesnosti a bezpečnosti dat',
      'Week volatility': 'Volatilita týdne',
      'Weekly Review': 'Týdenní přehled',
      'Weekly architecture': 'Architektura týdne',
      'Weekly compliance': 'Týdenní plnění plánu',
      'Weekly strategy memo': 'Týdenní strategické memo',
      'Welcome Back Replay': 'Replay po návratu',
      'What To Do Today': 'Co dnes dělat',
      'What it means now': 'Co to teď znamená',
      'What the effort means': 'Co to úsilí znamená',
      'What to do': 'Co dělat',
      'What to log next': 'Co zapsat dál',
      'What today should look like, and how the next 6 days are likely to evolve if you follow the coach cleanly.':
          'Jak má vypadat dnešek a jak se nejspíš vyvine dalších 6 dní, když se budeš trenéra držet čistě.',
      'Why The Score Moved': 'Proč se skóre pohnulo',
      'Winter': 'Zima',
      'Workload Index (ACWR)': 'Index zátěže (ACWR)',
      'Workout analysis': 'Analýza tréninku',
      'World Archive Expansion': 'Rozšíření světového archivu',
      'World, European, and regional news in one place':
          'Světové, evropské i regionální novinky na jednom místě',
      'YOU': 'TY',
      'You agree to use the App only for lawful purposes and in accordance with these Terms. You shall not:\\n\\n• Use the App in any way that violates applicable laws\\n• Attempt to gain unauthorized access to any systems\\n• Interfere with or disrupt the App or servers\\n• Transmit any harmful code or malicious content\\n• Impersonate any person or entity':
          'Souhlasíš s tím, že budeš Aplikaci používat pouze k zákonným účelům a v souladu s těmito Podmínkami. Nesmíš:\\n\\n• Používat Aplikaci jakýmkoli způsobem, který porušuje platné zákony\\n• Pokoušet se získat neoprávněný přístup k jakýmkoli systémům\\n• Zasahovat do Aplikace nebo serverů či narušovat jejich provoz\\n• Přenášet škodlivý kód nebo závadný obsah\\n• Vydávat se za jakoukoli osobu nebo subjekt',
      'You have the right to:\\n\\n• Access your personal data\\n• Correct inaccurate data\\n• Delete your account and data\\n• Export your data in a portable format\\n• Opt out of certain data collection\\n\\nTo exercise these rights, please contact us through the app.':
          'Máš právo:\\n\\n• Získat přístup ke svým osobním údajům\\n• Opravit nesprávné údaje\\n• Smazat svůj účet a data\\n• Exportovat svá data v přenositelném formátu\\n• Odmítnout některé shromažďování dat\\n\\nPro uplatnění těchto práv nás prosím kontaktuj přes aplikaci.',
      'Your Rights': 'Tvoje práva',
      'Your dashboard is simplified to reduce cognitive load. Re-enable Athlete or Experimental mode under settings at any time.':
          'Tvůj přehled je zjednodušený, aby snížil kognitivní zátěž. Režim Atlet nebo Experimentální můžeš kdykoli zapnout zpátky v nastavení.',
      'Your data is stored securely using industry-standard encryption. We use AWS Serverless as our backend service provider, which maintains appropriate security certifications and protocols.\\n\\nYou can export or delete your data at any time through the app settings.':
          'Tvoje data jsou uložena bezpečně pomocí šifrování podle oborového standardu. Jako poskytovatele backendu využíváme AWS Serverless, který má odpovídající bezpečnostní certifikace a protokoly.\\n\\nData si můžeš kdykoli exportovat nebo smazat v nastavení aplikace.',
      'Your locker becomes more valuable when it behaves like a rotation advisor, not just a catalog of shoes and gear.':
          'Tvoje skříňka má větší cenu, když funguje jako rádce přes rotaci, ne jako pouhý katalog bot a vybavení.',
      'Your monthly training cockpit with streaks, load and daily rhythm in one place.':
          'Tvůj měsíční tréninkový kokpit se sériemi, zátěží a denním rytmem na jednom místě.',
      'Your profile XP just became more valuable, because Game Mode spends the same wallet.':
          'Tvoje XP z profilu má teď větší cenu, protože Herní režim čerpá ze stejné peněženky.',
      'Zone Intel': 'Přehled zón',
      'Zone snapshot': 'Snímek zóny',
      'built for motion': 'stvořeno pro pohyb',
      'entries': 'záznamů',
      'kilometers': 'kilometry',
      'loading experience': 'načítání zážitku',
      'profile level': 'úroveň profilu',
      'session slots': 'tréninkových slotů',
      'tier': 'úroveň',
      '⚡ FIRED UP': '⚡ NABUZENÝ',
      '✨ 9:16 Ultra HD Story rendered and copied to clipboard!':
          '✨ 9:16 Ultra HD Story vyrenderovaná a zkopírovaná do schránky!',
      '🔥 HOT': '🔥 ŽHAVÉ',
      'Lane': 'Dráha',
      'Pin': 'Připnout',
      'Unpin': 'Odepnout',
      // Second localisation wave.
      '(YOU)': '(TY)',
      '+1.8 T-score': '+1.8 T-skóre',
      '+100 GET': '+100 GET',
      '+110% browning': '+110% hnědnutí',
      '+120% ribozomy': '+120% ribozomů',
      '+150 XP (Agility & Strength)': '+150 XP (obratnost a síla)',
      '+32% novotvorba': '+32% novotvorba',
      '+38% K+ / H+ ionty': '+38% K+ / H+ ionty',
      '+48% exprese': '+48% exprese',
      '+64% plasticita': '+64% plasticita',
      '+64% transport': '+64% transport',
      '+74% sekrece': '+74% sekrece',
      '+76% proliferace': '+76% proliferace',
      '+78% exprese': '+78% exprese',
      '+82% aktivita': '+82% aktivita',
      '+82% anabolismus': '+82% anabolismus',
      '+85% Tyr397': '+85% Tyr397',
      '+88% euchromatin': '+88% euchromatinu',
      '+92% neurotrofin': '+92% neurotrofinů',
      '+94% indukce': '+94% indukce',
      '-1.2 mmHg': '-1.2 mmHg',
      '-3 hod': '-3 hod',
      '-42% 5-mC metylace': '-42% 5-mC metylace',
      '-6 hod': '-6 hod',
      '-68% smyk na L4-S1': '-68% smyk na L4-S1',
      '0 min': '0 min',
      '0.35 mL/min': '0.35 mL/min',
      '0.38 MPa': '0.38 MPa',
      '0.8 (Undertrained)': '0,8 (nedotrénováno)',
      '0.85 mol/mol': '0.85 mol/mol',
      '1.3 (Sweet Spot)': '1.3 (Sweet Spot)',
      '1.42 MPa (14 bar)': '1.42 MPa (14 bar)',
      '1.42 mV RMS': '1.42 mV RMS',
      '1.5 (Danger)': '1.5 (nebezpečí)',
      '1.8 μM peak': '1.8 μM vrchol',
      '10 minut (Zrychleno)': '10 minut (zrychleno)',
      '100 BPM (Regenerace)': '100 BPM (Regenerace)',
      '100% feature engagement! All registered features have active usage logs.':
          '100% zapojení funkcí! Všechny registrované funkce mají aktivní záznamy o používání.',
      '12.8 µmol/g/min': '12.8 µmol/g/min',
      '130 mm H₂O hydrostatika': '130 mm H₂O hydrostatika',
      '14.5 mmHg': '14.5 mmHg',
      '148 BPM': '148 BPM',
      '155 mmol/kg': '155 mmol/kg',
      '165/82 mmHg': '165/82 mmHg',
      '18% posun spektra': '18% posun spektra',
      '19.2 L/min': '19.2 L/min',
      '19:35 min (3:55/km)': '19:35 min (3:55/km)',
      '2.8 μL/min/g': '2.8 μL/min/g',
      '22 mmHg': '22 mmHg',
      '24 mmol/kg': '24 mmol/kg',
      '25 minut (Standard)': '25 minut (Standard)',
      '25% recoil tah': '25% recoil tah',
      '25k mol/s': '25k mol/s',
      '280 kPa': '280 kPa',
      '340 kPa': '340 kPa',
      '360° SKEN...': '360° SKEN...',
      '38 μmol/g/s': '38 μmol/g/s',
      '380 mmol/kg': '380 mmol/kg',
      '3D CEREBRAL SCANNER': '3D MOZKOVÝ SKENER',
      '3D HOLOSKEN GLB': '3D HOLOSKEN GLB',
      '3D SPATIAL AUDIO CO-RUNNER HUD': '3D PROSTOROVÝ ZVUK – HUD SPOLUBĚŽCE',
      '3D SPATIAL PACING & ACOUSTIC CO-RUNNER':
          '3D PROSTOROVÉ TEMPO & AKUSTICKÝ SPOLUBĚŽEC',
      '42 mmHg': '42 mmHg',
      '420 kPa': '420 kPa',
      '45 minut (Deep work)': '45 minut (Deep work)',
      '6.5 cm posun': '6,5 cm posun',
      '6.8 mmol/L': '6.8 mmol/L',
      '62 mL/kg/min': '62 mL/kg/min',
      '64 mmol/kg/pH': '64 mmol/kg/pH',
      '68 mmol/kg': '68 mmol/kg',
      '74 mL/100g/min': '74 mL/100g/min',
      '78% hydratace': '78% hydratace',
      '8.4% objemu': '8.4% objemu',
      '9.5 mmHg': '9.5 mmHg',
      '90 min': '90 min',
      '94% saturace': '94% saturace',
      '95 MPa UTS': '95 MPa UTS',
      '9:16 Story Studio': '9:16 Story Studio',
      'A command center that explains what to do next.':
          'Velitelské centrum, které ti řekne, co dělat dál.',
      'A fast self-check helps explain noisy recovery days and gives you the same behavioural depth as coaching apps, without backend AI cost.':
          'Rychlá sebekontrola pomůže vysvětlit rozkolísané dny regenerace a dá ti stejnou behaviorální hloubku jako trenérské aplikace, bez nákladů na serverovou AI.',
      'A first stack that fits the user before the user has to figure it out.':
          'První stack, který ti sedne dřív, než na to musíš přijít sám.',
      'A forward view that shows where the curve is bending.':
          'Pohled dopředu, který ukazuje, kam se křivka ohýbá.',
      'A plan that gets confirmed is stronger than a plan that just gets shared.':
          'Potvrzený plán je silnější než plán, který jen někomu pošleš.',
      'A week with rhythm beats a week full of effort.':
          'Týden s rytmem porazí týden plný dřiny.',
      'ACETYLACE H3K9/27ac:': 'ACETYLACE H3K9/27ac:',
      'ACHIEVEMENTS': 'ÚSPĚCHY',
      'ACTIVE': 'AKTIVNÍ',
      'ACTIVE CONTRACT': 'AKTIVNÍ KONTRAKT',
      'ACTIVITY PHOTO OVERLAY & BRAND PROMO STUDIO':
          'PŘEKRYV FOTEK Z AKTIVITY & PROMO STUDIO ZNAČKY',
      'AChE CLEARANCE:': 'CLEARANCE AChE:',
      'ADAPTACE & MONITOR STAGNACE': 'ADAPTACE & MONITOR STAGNACE',
      'AI Autopilot Plan': 'Plán AI autopilota',
      'AI Coaching Insights': 'Poznatky AI kouče',
      'AI Shadow Duel': 'Duel se stínem AI',
      'AKCE': 'AKCE',
      'AKTIVACE Pax7+:': 'AKTIVACE Pax7+:',
      'AKTIVOVAT': 'AKTIVOVAT',
      'ALCHYMIE': 'ALCHYMIE',
      'ALTITUDE ACCLIMATIZATION & EPO RESPONSE':
          'AKLIMATIZACE NA VÝŠKU A ODPOVĚĎ EPO',
      'ANALYTICS & PRODUCT HEALTH': 'ANALYTIKA & STAV PRODUKTU',
      'ANNULUS SMYK:': 'ANNULUS SMYK:',
      'AR Conquest District': 'AR dobyvatelská čtvrť',
      'ATHLETE STATS': 'STATISTIKY ATLETA',
      'AUDIO': 'AUDIO',
      'Academy lesson marked as mastered.':
          'Lekce akademie označena jako zvládnutá.',
      'Academy progress should stay tied to real-world evidence instead of drifting into theory.':
          'Postup v akademii musí zůstat navázaný na reálné důkazy, ne sklouznout do teorie.',
      'Accent Color': 'Barva zvýraznění',
      'Accountability Coach': 'Kouč odpovědnosti',
      'Action Window': 'Okno pro akci',
      'Active protocol cleared.': 'Aktivní protokol byl zrušen.',
      'Active sprint cleared.': 'Aktivní sprint zrušen.',
      'Acute / Chronic Load': 'Akutní / chronická zátěž',
      'Adaptace plazmy, EPO stimulace a hematokrit:':
          'Adaptace plazmy, stimulace EPO a hematokrit:',
      'Adaptive Alerts': 'Adaptivní upozornění',
      'Adaptive Setup': 'Adaptivní nastavení',
      'Add': 'Přidat',
      'Add coach seat': 'Přidat místo pro trenéra',
      'Add ingredients with an exact amount so this can be logged fast later.':
          'Přidej suroviny s přesným množstvím, ať se to dá později rychle zapsat.',
      'Add package lane': 'Přidat dráhu balíčků',
      'Advanced command signals': 'Pokročilé velitelské signály',
      'Aero & Running Economy': 'Aerodynamika a běžecká ekonomika',
      'Alert Routing': 'Směrování upozornění',
      'Alfa-motoneurony': 'Alfa-motoneurony',
      'All types': 'Všechny typy',
      'Athlete Card': 'Karta atleta',
      'Athlete Profile': 'Profil atleta',
      'Athlete card sharing was dismissed.':
          'Sdílení karty atleta bylo zrušeno.',
      'Autopilot Day': 'Den na autopilota',
      'Away for ': 'Pryč na ',
      'BACKGROUND SYNC QUEUE MONITOR': 'MONITOR FRONTY SYNCHRONIZACE NA POZADÍ',
      'BANISTER TAPER & SUPERCOMPENSATION MODEL':
          'BANISTERŮV MODEL TAPERU & SUPERKOMPENZACE',
      'BENEFIT PRO ATLETA: ': 'BENEFIT PRO ATLETA: ',
      'BIO-AURA VYVEZENA DO MATRICE!': 'BIO-AURA VYVEZENA DO MATRICE!',
      'BPM': 'BPM',
      'Back to newsroom': 'Zpět na novinky',
      'Bio-XP Progres': 'Bio-XP progres',
      'Breakfasts, snacks, lunches, dinners, buchty and workout meals with filters, ingredients, steps and 1-serving Library saves.':
          'Snídaně, svačiny, obědy, večeře, buchty a tréninková jídla s filtry, ingrediencemi, postupem a ukládáním po jedné porci do Knihovny.',
      'Build meals that are actually good.':
          'Sestav jídla, která opravdu stojí za to.',
      'Build your own operating system': 'Postav si vlastní operační systém',
      'C:F RATIO:': 'POMĚR C:F:',
      'CALCULATED COMPARISON': 'VYPOČTENÉ SROVNÁNÍ',
      'CALIBRATE SWEAT RATE': 'KALIBROVAT MÍRU POCENÍ',
      'CARBON': 'KARBON',
      'CGM disconnected': 'CGM odpojen',
      'CLEARANCE p62:': 'CLEARANCE p62:',
      'CLOSE': 'ZAVŘÍT',
      'CNS DIAGNOSTIKA NEUROLOGA (CZ)': 'CNS DIAGNOSTIKA NEUROLOGA (CZ)',
      'CNS OBNOVA': 'CNS OBNOVA',
      'CNS: ': 'CNS: ',
      'CO Z TOHO PLYNE': 'CO Z TOHO PLYNE',
      'COACH': 'TRENÉR',
      'COACH ANALYSIS': 'ANALÝZA TRENÉRA',
      'COACH FEEDBACK': 'ZPĚTNÁ VAZBA TRENÉRA',
      'COLOR DOPPLER:': 'BAREVNÝ DOPPLER:',
      'COMMAND CENTER': 'VELITELSKÉ CENTRUM',
      'COMPETITION TYPE': 'TYP SOUTĚŽE',
      'COPY & SHARE': 'KOPÍROVAT A SDÍLET',
      'CORE SYSTEM CONNECTIVITY': 'PŘIPOJENÍ JÁDRA SYSTÉMU',
      'CORE: ': 'CORE: ',
      'CREATE YOUR ATHLETE': 'VYTVOŘ SVÉHO ATLETA',
      'CRIT': 'CRIT',
      'CROSSOVER POINT: TUKY vs. SACHARIDY':
          'CROSSOVER POINT: TUKY vs. SACHARIDY',
      'CYBER DECK: SYSTEM HEALTH': 'CYBER DECK: STAV SYSTÉMU',
      'CYTOSOL [Ca²⁺]:': 'CYTOSOL [Ca²⁺]:',
      'Career Summary': 'Přehled kariéry',
      'Cena': 'Cena',
      'Cena kompletu': 'Cena kompletu',
      'Cena upgradu budovy': 'Cena upgradu budovy',
      'Challenge Control Center': 'Řídicí centrum výzev',
      'Challenge Wall': 'Zeď výzev',
      'Challenges that steer behaviour, not just celebrate it.':
          'Výzvy, které chování usměrňují, ne ho jen oslavují.',
      'Choose Training': 'Vyber trénink',
      'Choose a sensor path. This app uses CGM as a trust multiplier for meal decoding, not just as another raw graph.':
          'Vyber cestu se senzorem. Tahle aplikace používá CGM jako násobič důvěry při dekódování jídla, ne jako další syrový graf.',
      'Choose not only the move, but the right force behind it.':
          'Vyber nejen pohyb, ale i správnou sílu za ním.',
      'Choose the refresh path most likely to still look smart after the next real signal arrives.':
          'Vyber cestu obnovy, která bude dávat smysl i po příchodu dalšího reálného signálu.',
      'Choose the right alert force, not just the right alert topic.':
          'Zvol správnou sílu upozornění, ne jen správné téma.',
      'Choose the right move only when the timing has earned it.':
          'Zvol správný tah až ve chvíli, kdy si to načasování zaslouží.',
      'Clear': 'Vymazat',
      'Close': 'Zavřít',
      'Co-Runner (3D)': 'Spoluběžec (3D)',
      'Coach': 'Trenér',
      'Coach Ops Command': 'Velín trenéra',
      'Coach operations with real signal behind it.':
          'Trenérské operace, za kterými stojí skutečný signál.',
      'Coach picks': 'Výběr trenéra',
      'Recommended workouts for current phase':
          'Doporučené tréninky pro aktuální fázi',
      'Workout detail': 'Detail tréninku',
      'WORKOUT PROFILE': 'Profil tréninku',
      'Intervals & Recovery': 'Intervaly & odpočinek',
      'Threshold Tempo': 'Tempový běh',
      'Aerobic Base': 'Aerobní báze',
      'Full Session': 'Kompletní trénink',
      'Active recovery': 'Aktivní regenerace',
      'Steady base': 'Stabilní báze',
      'Speed & intervals': 'Rychlost & intervaly',
      'Trails & mixed': 'Traily & pestrost',
      'Coach rebuilt the week from your availability and data.':
          'Kouč přestavěl týden podle tvé dostupnosti a dat.',
      'Command Deck': 'Velitelský můstek',
      'Command Deck unavailable': 'Command Deck není dostupný',
      'Commerce Command': 'Velení obchodu',
      'Commerce driven by outcomes, not billing noise.':
          'Obchod řízený výsledky, ne šumem faktur.',
      'Commitment loop reset.': 'Smyčka závazku resetována.',
      'Community Command Center': 'Velitelské centrum komunity',
      'Complete and close': 'Dokončit a zavřít',
      'Completion Loop': 'Smyčka dokončení',
      'Confidence Envelope': 'Pásmo spolehlivosti',
      'Confidence Preservation Planner': 'Plánovač udržení sebedůvěry',
      'Confidence Recovery ETA': 'Odhad obnovy spolehlivosti',
      'Configure 100 lifestyle, terrain, prehab, and nutrition variables driving the AI engine.':
          'Nastav 100 proměnných životního stylu, terénu, prehabu a výživy, které pohánějí AI engine.',
      'Connect CGM layer': 'Připojit vrstvu CGM',
      'Connections are not enough. Decision quality is the goal.':
          'Propojení nestačí. Cílem je kvalita rozhodnutí.',
      'Content that knows when it matters.':
          'Obsah, který ví, kdy na něm záleží.',
      'Counterfactual Coach': 'Kontrafaktuální kouč',
      'Create a mission with its own target, social pressure, and consistency rule.':
          'Vytvoř misi s vlastním cílem, sociálním tlakem a pravidlem konzistence.',
      'Create custom habit': 'Vytvořit vlastní návyk',
      'Create lane': 'Vytvořit dráhu',
      'Create offer lane': 'Vytvořit nabídkovou dráhu',
      'Create seat': 'Vytvořit místo',
      'Crossover Point (AeT)': 'Bod překřížení (AeT)',
      'Current streak': 'Aktuální série',
      'Custom habits let you turn coaching process into product: sunlight, caffeine cutoff, protein feedings, rehab work, breathwork, or any repeatable behaviour that moves outcomes.':
          'Vlastní návyky ti umožní proměnit trenérský proces v produkt: sluneční světlo, poslední kofein dne, dávky bílkovin, rehabilitace, dechová cvičení nebo jakékoli opakovatelné chování, které hýbe výsledky.',
      'Customize': 'Přizpůsobit',
      'Cyber-RPG Nexus': 'Cyber-RPG Nexus',
      'DEFAULT': 'VÝCHOZÍ',
      'DEKOMPRESE / KONEC': 'DEKOMPRESE / KONEC',
      'DEMETYLACE PGC-1α:': 'DEMETYLACE PGC-1α:',
      'DETEKCE HYPERVENTILACE (RESPIRATION RATE)':
          'DETEKCE HYPERVENTILACE (RESPIRATION RATE)',
      'DNES': 'DNES',
      'DOBA KONTAKTU (L/R GCT)': 'DOBA KONTAKTU (L/R GCT)',
      'DRAG ROTUJE (3D) • PINCH ZOOM • INERCIE':
          'DRAG ROTUJE (3D) • PINCH ZOOM • INERCIE',
      'Daily Tags And Notes': 'Denní štítky a poznámky',
      'Daily cockpit': 'Denní kokpit',
      'Daily context saved': 'Denní kontext uložen',
      'Daily recovery check-in': 'Denní kontrola regenerace',
      'Daily reward ladder': 'Denní žebřík odměn',
      'Data Truth': 'Pravdivost dat',
      'Decide when waiting is smarter than refreshing right away.':
          'Rozhodni, kdy je čekání chytřejší než okamžitá aktualizace.',
      'Decision Validity Horizon': 'Horizont platnosti rozhodnutí',
      'Delete': 'Smazat',
      'Den 1': 'Den 1',
      'Den 3': 'Den 3',
      'Den 5 (Dnes)': 'Den 5 (Dnes)',
      'Den adaptace': 'Den adaptace',
      'Details': 'Podrobnosti',
      'Device Signal Command': 'Řízení signálů zařízení',
      'Doba opory na zemi': 'Doba opory na zemi',
      'Domov (0h)': 'Domov (0h)',
      'Done': 'Hotovo',
      'Draft suggested ticket': 'Připravit navržený tiket',
      'Drafting should feel like a return-worthy game loop, not just a tiny control buried inside athletics.':
          'Draft má působit jako herní smyčka, ke které se chceš vracet, ne jako drobné ovládání zastrčené někde v atletice.',
      'Drill Sergeant': 'Výcvikový seržant',
      'EEG Neuro-Feedback': 'EEG neurofeedback',
      'EHL / Tibialis ant.': 'EHL / Tibialis ant.',
      'ENZYM LOX:': 'ENZYM LOX:',
      'EPO STIMULACE': 'STIMULACE EPO',
      'EXCHANGES TIMING': 'ČASOVÁNÍ PŘEDÁVEK',
      'EXERGAMING & AUDIO ADVENTURE': 'EXERGAMING & AUDIO DOBRODRUŽSTVÍ',
      'EXPRESE': 'EXPRESE',
      'EXPRESE UCP-1:': 'EXPRESE UCP-1:',
      'Eat now': 'Sníst teď',
      'Edit': 'Upravit',
      'Edit card details': 'Upravit údaje karty',
      'Elite retention': 'Elitní retence',
      'Enter your athlete name to continue':
          'Zadej jméno svého atleta a pokračuj',
      'Enter your result to auto-calculate Scientific 5-Zones.':
          'Zadej výsledek a vědeckých 5 zón se dopočítá automaticky.',
      'Estimated VDOT Score': 'Odhadované skóre VDOT',
      'Event Hub': 'Centrum událostí',
      'Every command layer, one decision surface.':
          'Každá vrstva velení, jedna rozhodovací plocha.',
      'Every serious number should point back to real synced signal.':
          'Každé vážné číslo se musí opírat o reálně synchronizovaný signál.',
      'Execution Dose': 'Dávka provedení',
      'Execution runway': 'Prostor pro realizaci',
      'Experiment Sprint': 'Experimentální sprint',
      'Experiment sprint started. Keep it clean and measurable.':
          'Experimentální sprint spuštěn. Drž ho čistý a měřitelný.',
      'Explore the architecture and dependencies of Runcyra\\\'s 112+ modules.':
          'Prozkoumej architekturu a závislosti 112+ modulů aplikace Runcyra.',
      'Export week to calendar': 'Exportovat týden do kalendáře',
      'Extenze palce a nohy': 'Extenze palce a nohy',
      'FAK FOSFORYLACE:': 'FOSFORYLACE FAK:',
      'FAN REACTION': 'REAKCE FANOUŠKŮ',
      'FEATURE POPULARITY (ACCESS COUNT)': 'OBLÍBENOST FUNKCÍ (POČET OTEVŘENÍ)',
      'FINISH & ATTACH': 'DOKONČIT A PŘIPOJIT',
      'FINISH PLANE (100.000m)': 'CÍLOVÁ ROVINA (100.000m)',
      'FLOW INDEX': 'INDEX FLOW',
      'FLOW STATE NEURO-PACING (MUSE EEG LINK)':
          'NEURO-PACING VE STAVU FLOW (MUSE EEG LINK)',
      'FLUX SLC6A8:': 'TOK SLC6A8:',
      'FOCUS BODY': 'ZAMĚŘENÍ NA TĚLO',
      'FOSFOKREATIN (PCr):': 'FOSFOKREATIN (PCr):',
      'FUSION %': 'FÚZE %',
      'Fallback Mode Orchestrator': 'Orchestrátor záložního režimu',
      'Fantasy Athletics': 'Fantasy atletika',
      'FatMax maximum:': 'Maximum FatMax:',
      'Featured first': 'Nejdřív doporučené',
      'Featured lesson': 'Doporučená lekce',
      'First-week focus': 'Zaměření prvního týdne',
      'Fitness Cookbook': 'Fitness kuchařka',
      'Forecast Command': 'Velín předpovědi',
      'Forge a challenge': 'Vyhlásit výzvu',
      'Forma (TSB)': 'Forma (TSB)',
      'Forms that turn into priority, not paperwork.':
          'Formuláře, které se mění v prioritu, ne v papírování.',
      'Formula: Max HR = 220 - Age is just an estimate. For accurate zones, do a max HR test.':
          'Vzorec: max. TF = 220 - věk je jen odhad. Pro přesné zóny si udělej test maximální TF.',
      'Free XP': 'Volné XP',
      'GEMINI COACH DIAGNOSTIKA (CZ)': 'GEMINI COACH DIAGNOSTIKA (CZ)',
      'GET COINY': 'ZÍSKAT COINY',
      'GLUT4 SENZITIVITA:': 'GLUT4 SENZITIVITA:',
      'GLYK: ': 'GLYK: ',
      'GLYKOGEN': 'GLYKOGEN',
      'GPS Route & Elevation Tracker': 'Sledování trasy GPS a převýšení',
      'Garmin (Multi-Band GNSS)': 'Garmin (vícepásmový GNSS)',
      'Glance first': 'Nejdřív přehled',
      'Glucose Command Center': 'Glukóza a metabolismus',
      'Glucose checkpoint added': 'Kontrolní bod glykémie přidán',
      'Glucose without the dumb graph problem.':
          'Glukóza bez problému s hloupými grafy.',
      'Guild Pevnost 3D': 'Pevnost gildy 3D',
      'HEALTH SCORE': 'SKÓRE ZDRAVÍ',
      'HISTORICAL PROGRESS ESTIMATES': 'HISTORICKÉ ODHADY POKROKU',
      'HISTORIE POBYTU V HYPOXII': 'HISTORIE POBYTU V HYPOXII',
      'HISTORIE STABILITY CHROMATIDY': 'HISTORIE STABILITY CHROMATIDY',
      'HLASITOST:': 'HLASITOST:',
      'HOTOVO': 'HOTOVO',
      'HYPOXIE 🚨': 'HYPOXIE 🚨',
      'Habit completion': 'Plnění návyků',
      'Habits & Check-ins Command': 'Centrum návyků a check-inů',
      'Head Coach': 'Hlavní trenér',
      'Health Records Vault': 'Trezor zdravotních záznamů',
      'Healthy': 'V pořádku',
      'Here\\\'s what happened': 'Co se stalo',
      'High': 'Vysoká',
      'Hladina adaptace plazmy': 'Hladina adaptace plazmy',
      'Hustota potu': 'Hustota potu',
      'Hydratace & Osmolalita': 'Hydratace & osmolalita',
      'Hydration': 'Hydratace',
      'Hydration liters': 'Hydratace v litrech',
      'H⁺ akumulace v cytosolu': 'Akumulace H⁺ v cytosolu',
      'I-strip / Y-strip aplikace': 'Aplikace I-strip / Y-strip',
      'IAP VALSALVA:': 'IAP VALSALVA:',
      'INCOMING': 'PŘÍCHOZÍ',
      'INDEX AKLIMATIZACE': 'INDEX AKLIMATIZACE',
      'INDEX OSMOLALITY KRVE': 'INDEX OSMOLALITY KRVE',
      'INDEX VAZODILATACE (93)': 'INDEX VAZODILATACE (93)',
      'INJURY RISK': 'RIZIKO ZRANĚNÍ',
      'INTEGRIN α7β1:': 'INTEGRIN α7β1:',
      'Import route from file': 'Importovat trasu ze souboru',
      'Index sweat rate': 'Index rychlosti pocení',
      'Inhibice: 14%': 'Inhibice: 14%',
      'Inspect feature popularity, live latency budgets, and health scores.':
          'Prohlédni si oblíbenost funkcí, aktuální rozpočty latence a skóre stavu.',
      'Install Health Connect': 'Nainstalovat Health Connect',
      'Intervention Memory': 'Paměť zásahů',
      'Intervention Queue': 'Fronta zásahů',
      'JET LAG EXPEDITED RECOVERY SCHEDULE':
          'ZRYCHLENÝ PLÁN ZOTAVENÍ PO JET LAGU',
      'KALIBRACE SIMULACE': 'KALIBRACE SIMULACE',
      'KATEGORIE CVIKU:': 'KATEGORIE CVIKU:',
      'KOLAGEN I / III:': 'KOLAGEN I / III:',
      'KOMPLET': 'KOMPLET',
      'KOMPLETACE ULIC (CITYSTRIDES)': 'KOMPLETACE ULIC (CITYSTRIDES)',
      'KONCENTRACE HYALURONANU:': 'KONCENTRACE HYALURONANU:',
      'KONEC': 'KONEC',
      'KONSOLIDOVAT A OBSADIT SEKTOR (CLAIM)':
          'KONSOLIDOVAT A OBSADIT SEKTOR (CLAIM)',
      'KREBS LINEAR': 'KREBS LINEÁRNĚ',
      'KRYSTALY': 'KRYSTALY',
      'KYBER-VLCI NA DOSAH!': 'KYBER-VLCI NA DOSAH!',
      'Kakao (Focus)': 'Kakao (Focus)',
      'Kaliper B-mode sonografie': 'Kaliper a B-mode sonografie',
      'Kapacita translace': 'Kapacita translace',
      'Know how long the current recommendation stays honest before it expires.':
          'Zjisti, jak dlouho aktuální doporučení platí, než vyprší.',
      'Kondice (CTL)': 'Kondice (CTL)',
      'Koupit': 'Koupit',
      'Koupit komplet': 'Koupit komplet',
      'Kurkuma (Shield)': 'Kurkuma (Shield)',
      'L/R BALANC DOPADU': 'L/R ROVNOVÁHA DOPADU',
      'L4-L5 TLAK (IDP):': 'L4-L5 TLAK (IDP):',
      'LAKTO-KYBER DRAGO': 'LAKTO-KYBER DRAGO',
      'LET\\\'S GO': 'JDEME NA TO',
      'LIVE API TRACING BUFFER (CIRCULAR LOG)':
          'ŽIVÝ BUFFER TRASOVÁNÍ API (KRUHOVÝ LOG)',
      'LIVE INTELLIGENCE LOG': 'ŽIVÝ ZÁZNAM ANALÝZ',
      'LIVE KINETIKA': 'LIVE KINETIKA',
      'LIVE LATENCY VS PERFORMANCE BUDGETS':
          'ŽIVÁ LATENCE VS. VÝKONNOSTNÍ LIMITY',
      'LIVE MUSCLE OXYGEN & 3D pacing TELEMETRY':
          'SVALOVÝ KYSLÍK ŽIVĚ & 3D pacing TELEMETRIE',
      'LIVE PODOSKOP': 'LIVE PODOSKOP',
      'LIVE SARKOMERA (60 FPS)': 'LIVE SARKOMERA (60 FPS)',
      'LIVE TELEMETRIE KLANU (EKG PULSY)': 'LIVE TELEMETRIE KLANU (EKG PULZY)',
      'LIVE TERMOGRAFIE': 'ŽIVÁ TERMOGRAFIE',
      'LIVE TRANSKRIPTOM': 'LIVE TRANSKRIPTOM',
      'LIVE rPPG FACE MESH': 'LIVE rPPG FACE MESH',
      'LOCKED': 'ZAMČENO',
      'LOCUS OK': 'LOCUS OK',
      'Lab panel added to Health Records Vault':
          'Laboratorní panel přidán do trezoru zdravotních záznamů',
      'Latest first': 'Nejnovější první',
      'Launch forged challenge': 'Spustit vytvořenou výzvu',
      'Launch intake': 'Spustit vstupní dotazník',
      'Leaderboard #3': 'Žebříček #3',
      'Leaderboard #4': 'Žebříček #4',
      'Lesson board': 'Nástěnka lekcí',
      'Library connection': 'Propojení s knihovnou',
      'Limited mode': 'Omezený režim',
      'Live Glassmorphic Editor': 'Živý glassmorphic editor',
      'Live Race Companion': 'Živý průvodce závodem',
      'Log Glucose Value': 'Zaznamenat hodnotu glukózy',
      'Low': 'Nízká',
      'MAPA GENOMU': 'MAPA GENOMU',
      'MENSTRUAL & HORMONE-DRIVEN LOAD ADJUSTER':
          'ÚPRAVA ZÁTĚŽE PODLE MENSTRUACE A HORMONŮ',
      'MEP AMPLITUDA (M1):': 'MEP AMPLITUDA (M1):',
      'METATARZY I-V:': 'METATARZY I-V:',
      'METODIKA PRO TAPER:': 'METODIKA PRO TAPER:',
      'MITOCHONDRIAL RESPIRATORY EXCHANGE RATIO':
          'MITOCHONDRIÁLNÍ RESPIRAČNÍ VÝMĚNNÝ POMĚR',
      'MOJE KONTROLA: 48%': 'MOJE KONTROLA: 48%',
      'MOJE STAMINA BODY': 'MOJE STAMINA BODY',
      'MOMENT HYBNOSTI (L):': 'MOMENT HYBNOSTI (L):',
      'MYGROWTH AKADEMIE': 'MYGROWTH AKADEMIE',
      'Maca (Power)': 'Maca (síla)',
      'Manual glucose checkpoint added': 'Ruční záznam glukózy přidán',
      'Mark complete': 'Označit jako splněné',
      'Mark reviewed': 'Označit jako zkontrolované',
      'Matcha (Speed)': 'Matcha (rychlost)',
      'Mechanotransdukce tahu': 'Mechanotransdukce tahu',
      'Meet signal board': 'Signální tabule závodu',
      'Mud and dirt splatters from tartan shoes accumulate dynamically in real time on the athlete uniform kit and skin. Heavy splattering indicates a wet, high-effort race.':
          'Bláto a nečistoty z tretr na tartanu se v reálném čase dynamicky nabalují na dres i kůži atleta. Silné zastříkání znamená mokrý závod odběhnutý naplno.',
      'NASAZENO': 'NASAZENO',
      'NEURO-KOKTEJL': 'NEURO-KOKTEJL',
      'NEUROTRANSMITTER SYNAPTIC DYNAMICS':
          'SYNAPTICKÁ DYNAMIKA NEUROTRANSMITERŮ',
      'NOW': 'TEĎ',
      'NUCLEUS VODA:': 'NUCLEUS VODA:',
      'Nad prahem LT2 (4.0)': 'Nad prahem LT2 (4.0)',
      'Next best moves': 'Další nejlepší kroky',
      'Next reward': 'Další odměna',
      'No POST request traces captured in circular buffer yet.':
          'V kruhovém bufferu zatím nejsou zachycené žádné trasy POST požadavků.',
      'No background sync jobs registered yet.':
          'Zatím nejsou registrované žádné úlohy synchronizace na pozadí.',
      'No data': 'Žádná data',
      'No data yet': 'Zatím žádná data',
      'No feature access events recorded yet.':
          'Zatím nebyly zaznamenány žádné události přístupu k funkcím.',
      'No new coaching insights at this moment. Continue your current routine!':
          'Zatím žádné nové trenérské postřehy. Pokračuj v současné rutině!',
      'Not enough quality running data yet. VO2max is now estimated mainly from your strongest usable efforts, so easy recovery runs should not drag the value down as much.':
          'Zatím není dost kvalitních běžeckých dat. VO2max se teď odhaduje hlavně z tvých nejsilnějších použitelných výkonů, takže lehké regenerační běhy by hodnotu neměly stahovat dolů tak výrazně.',
      'Not just checkboxes. Each habit keeps a target, streak, and weekly consistency so execution is obvious at a glance.':
          'Nejsou to jen zaškrtávátka. Každý návyk si drží cíl, sérii a týdenní konzistenci, takže je plnění vidět na první pohled.',
      'Nutrition Lead': 'Vedoucí výživy',
      'Nutrition Overview': 'Přehled výživy',
      'O Shoewise Planneru': 'O Shoewise Planneru',
      'OBRAT LC3-II:': 'OBRAT LC3-II:',
      'ODEMKNOUT': 'ODEMKNOUT',
      'ODKAZ NA PERK': 'ODKAZ NA PERK',
      'ODKAZ NA REGENERACI': 'ODKAZ NA REGENERACI',
      'OFFICIAL TV GRIT & WEAR TELEMETRY':
          'OFICIÁLNÍ TV TELEMETRIE HOUŽEVNATOSTI A OPOTŘEBENÍ',
      'OFFICIAL TV PHOTO FINISH TIMING':
          'OFICIÁLNÍ TV ČASOMÍRA S CÍLOVOU KAMEROU',
      'OSMOPROTEKCE:': 'OSMOPROTEKCE:',
      'OUTGOING': 'ODCHOZÍ',
      'OVERLAY KARTA VYVEZENA!': 'KARTA OVERLAY EXPORTOVÁNA!',
      'Open Fantasy Athletics': 'Otevřít Fantasy Athletics',
      'Open World Athletics profile': 'Otevřít profil World Athletics',
      'Open app settings': 'Otevřít nastavení aplikace',
      'Open game shop': 'Otevřít herní obchod',
      'Open ready-made breakfasts, lunches, dinners, desserts and 1-serving library saves.':
          'Otevři hotové snídaně, obědy, večeře, dezerty a jednoporcové recepty uložené v knihovně.',
      'Open resource': 'Otevřít zdroj',
      'Open the lab and health vault so recovery decisions can lean on longer-horizon biological context, not only today\\\'s live device signals.':
          'Otevři laboratoř a zdravotní trezor, ať se rozhodování o regeneraci může opřít o dlouhodobější biologický kontext, ne jen o dnešní živé signály ze zařízení.',
      'Operating modes that make the next day executable.':
          'Provozní režimy, díky kterým je další den proveditelný.',
      'Osmolarita 285 mOsm/kg': 'Osmolarita 285 mOsm/kg',
      'Outcome Timeline': 'Časová osa výsledků',
      'PALEC (Hallux):': 'PALEC (Hallux):',
      'PATA (Heel strike):': 'PATA (Heel strike):',
      'PAUSE': 'PAUZA',
      'PENALIZACE VO2 MAX': 'PENALIZACE VO2 MAX',
      'PHOTONIC BIOMODULATOR': 'FOTONICKÝ BIOMODULÁTOR',
      'PINK1/PARKIN:': 'PINK1/PARKIN:',
      'PLACE': 'UMÍSTĚNÍ',
      'PLNIT': 'PLNIT',
      'PNN DIGECE (MMP-9):': 'PNN DIGESCE (MMP-9):',
      'POSTGRES DATA METRICS': 'DATOVÉ METRIKY POSTGRES',
      'POSUN MDF SPEKTRA:': 'POSUN SPEKTRA MDF:',
      'POTVRDIT PROTOKOL': 'POTVRDIT PROTOKOL',
      'PRAHA STROMOVKA LOOP': 'OKRUH PRAHA STROMOVKA',
      'PREVIEW OVERLAY (INSTAGRAM STORY 9:16)':
          'NÁHLED PŘEKRYVU (INSTAGRAM STORY 9:16)',
      'PRO': 'PRO',
      'PRODUCT INTEL & METRICS': 'PRODUKTOVÁ DATA & METRIKY',
      'PRODUKCE MOKU (CSF):': 'PRODUKCE MOKU (CSF):',
      'PRONACE A DEVIACE CHODIDEL': 'PRONACE A DEVIACE CHODIDEL',
      'PUFR KAPACITA (β):': 'PUFRAČNÍ KAPACITA (β):',
      'PUSH LIVE ACTIVITY TO OS': 'ODESLAT LIVE ACTIVITY DO OS',
      'Pacing Zone': 'Zóna tempa',
      'Per serving': 'Na porci',
      'Performance Lab': 'Laboratoř výkonu',
      'Physio Rehab': 'Fyzioterapie',
      'Pick breakfast, snack, lunch, dinner, dessert or workout meals, narrow it down by goal and time, then save 1 serving straight to Library.':
          'Vyber snídani, svačinu, oběd, večeři, dezert nebo jídla k tréninku, zuž výběr podle cíle a času a ulož 1 porci rovnou do Knihovny.',
      'Pinned': 'Připnuto',
      'Plan Commitment': 'Závazek k plánu',
      'Plan Export': 'Export plánu',
      'Plan acknowledged. The follow-through loop is now live.':
          'Plán potvrzen. Kontrolní smyčka teď běží.',
      'Plan copied to clipboard.': 'Plán zkopírován do schránky.',
      'Platform / Layout': 'Platforma / rozvržení',
      'Please enter a valid reading': 'Zadej platnou hodnotu',
      'Post-workout': 'Po tréninku',
      'Power-stroke aktivita': 'Aktivita power-stroke',
      'Prague Speedstars': 'Prague Speedstars',
      'Prah LT2: 4.0 mmol/L': 'Prah LT2: 4.0 mmol/L',
      'Pre-built logic for the days that usually go sideways.':
          'Připravená logika pro dny, které se obvykle zvrtnou.',
      'Pre-workout': 'Před tréninkem',
      'Preload the day before friction gets a vote.':
          'Nachystej si den dopředu, dřív než dostane slovo tření.',
      'Preload the week before randomness writes it for you.':
          'Nachystej si týden dopředu, než ho za tebe napíše náhoda.',
      'Pressure Relief Proof': 'Důkaz odlehčení tlaku',
      'Prevence desenzitizace': 'Prevence desenzitizace',
      'Price whether the refresh is worth doing now, not just possible.':
          'Spočítej, jestli se obnova vyplatí udělat teď, ne jen jestli je možná.',
      'Protect first': 'Nejdřív chránit',
      'Protect strong decision confidence before it starts slipping.':
          'Chraň si silnou jistotu v rozhodování dřív, než začne klesat.',
      'Protein days': 'Proteinové dny',
      'Protocol Command': 'Řízení protokolu',
      'Protocol activated.': 'Protokol aktivován.',
      'Prove the intervention closed, then prove pressure moved.':
          'Dokaž, že se zásah uzavřel, a pak dokaž, že se pohnul tlak.',
      'Prove the whole system is unloading, not just one lucky metric.':
          'Ověř, že se odlehčuje celý systém, ne jen jedna náhodou příznivá metrika.',
      'Push payload': 'Synchronizovat widgety',
      'QUADRICEPS DUAL SYNC (91)': 'DUÁLNÍ SYNC KVADRICEPSŮ (91)',
      'RECOMMENDED NEXT STEPS': 'DOPORUČENÉ DALŠÍ KROKY',
      'RECOVERY TREND': 'TREND REGENERACE',
      'REGENERACE': 'REGENERACE',
      'REHABILITACE / PREVENCE:': 'REHABILITACE / PREVENCE:',
      'REQUIREMENTS': 'POŽADAVKY',
      'RESET KAMERY': 'RESET KAMERY',
      'RESET POHLEDU': 'RESET POHLEDU',
      'RESUME': 'POKRAČOVAT',
      'REWARDS': 'ODMĚNY',
      'RIVALS': 'RIVALOVÉ',
      'RUNCYRA': 'RUNCYRA',
      'RUNCYRA PRO': 'RUNCYRA PRO',
      'RUNCYRA SPOTLIGHT': 'RUNCYRA SPOTLIGHT',
      'RUNCYRA TODAY': 'RUNCYRA DNES',
      'RYCHLOST DEOXYGENACE:': 'RYCHLOST DEOXYGENACE:',
      'RYCHLOST MFCV:': 'RYCHLOST MFCV:',
      'Raise an alert only when the data and context really justify it.':
          'Vyvolej upozornění jen tehdy, když to data a kontext skutečně ospravedlňují.',
      'Rank the next move by leverage, not by noise.':
          'Seřaď další kroky podle dopadu, ne podle šumu.',
      'Rank the signals before they get a vote in the decision.':
          'Seřaď signály podle důležitosti dřív, než dostanou hlas v rozhodnutí.',
      'Rankings': 'Žebříčky',
      'Record route live with GPS': 'Zaznamenat trasu živě přes GPS',
      'Recovery Budget': 'Rozpočet regenerace',
      'Recovery Center': 'Centrum regenerace',
      'Recovery Dashboard': 'Přehled regenerace',
      'Recovery check-in saved.': 'Check-in regenerace uložen.',
      'Refresh signal map': 'Obnovit mapu signálů',
      'Refresh the right decision layers in the right order after a real trigger fires.':
          'Po skutečném spouštěči obnov správné rozhodovací vrstvy ve správném pořadí.',
      'Rekalibrovat': 'Rekalibrovat',
      'Relaxace myofibril': 'Relaxace myofibril',
      'Remember what repeatedly reduced pressure, not just what looked smart once.':
          'Pamatuj si, co opakovaně snižovalo tlak, ne jen to, co jednou vypadalo chytře.',
      'Remodelace perimyzia': 'Remodelace perimyzia',
      'Remove': 'Odebrat',
      'Remove ticket': 'Odebrat tiket',
      'Replaying API Request...': 'Přehrávám API požadavek...',
      'Reset commitment loop': 'Resetovat smyčku závazku',
      'Resource Vault Command': 'Řízení trezoru zdrojů',
      'Result copied to clipboard — paste anywhere to share!':
          'Výsledek zkopírován do schránky — vlož ho kamkoli a sdílej!',
      'Revalidation Cascade': 'Revalidační kaskáda',
      'Revalidation Deferral': 'Odklad revalidace',
      'Revalidation ROI': 'ROI revalidace',
      'Revalidation Regret Minimizer': 'Minimalizace lítosti při revalidaci',
      'Review Inbox Command': 'Zkontrolovat schránku',
      'Review health records': 'Projít zdravotní záznamy',
      'Rhythm Trainer': 'Trenér rytmu',
      'Riegel Race Predictions': 'Predikce závodů podle Riegela',
      'Route recorded successfully': 'Trasa byla úspěšně zaznamenána',
      'Rule Engine': 'Engine pravidel',
      'Run change like a sprint, not like a vague intention.':
          'Veď změnu jako sprint, ne jako mlhavé předsevzetí.',
      'RunCyra Academy': 'Akademie RunCyra',
      'Runcyra PLUS': 'Runcyra PLUS',
      'Runcyra PRO': 'Runcyra PRO',
      'SASP TOXICITA': 'TOXICITA SASP',
      'SATURACE SpO₂:': 'SATURACE SpO₂:',
      'SAVE ROUTE': 'ULOŽIT TRASU',
      'SCANNING GENOME: ': 'SKENOVÁNÍ GENOMU: ',
      'SDNN (VARIABILITA)': 'SDNN (VARIABILITA)',
      'SEKTOR DOBYT!': 'SEKTOR DOBYT!',
      'SELECT': 'VYBRAT',
      'SIGN DEAL': 'PODEPSAT SMLOUVU',
      'SIMULACE RAMP-TESTU VENTILACE PLIC':
          'SIMULACE RAMP-TESTU VENTILACE PLIC',
      'SIMULOVAT CVIK': 'SIMULOVAT CVIK',
      'SKEN ALARMU': 'SKEN ALARMU',
      'SKENER ZRANITELNOSTI & PREVENCE (ACWR)':
          'SKENER ZRANITELNOSTI & PREVENCE (ACWR)',
      'SKIN: ': 'SKIN: ',
      'SMAZAT DNA PROFIL Z LOCKERU': 'SMAZAT DNA PROFIL Z LOCKERU',
      'SOIL MUD SPLATTER': 'BLÁTIVÉ CÁKANCE',
      'SOVA': 'SOVA',
      'SPEKTROGRAM EXPRESE mRNA': 'SPEKTROGRAM EXPRESE mRNA',
      'SPEKTRUM (660nm vs 850nm)': 'SPEKTRUM (660nm vs 850nm)',
      'SPO2 SATURACE & HORIZONT HYPOXIE': 'SATURACE SPO2 & HORIZONT HYPOXIE',
      'SPONSORS': 'SPONZOŘI',
      'SPUSTIT VAGUS RESET PROTOKOL': 'SPUSTIT VAGUS RESET PROTOKOL',
      'START': 'START',
      'START GPS TRACKING': 'SPUSTIT SLEDOVÁNÍ GPS',
      'STATUS AI AUTOPILOTA': 'STATUS AI AUTOPILOTA',
      'STATUS DNA CHROMOSOMU': 'STATUS DNA CHROMOSOMU',
      'STATUS: ZEN MISTR': 'STATUS: ZEN MISTR',
      'STOP': 'STOP',
      'STRAIN BUDGET': 'ROZPOČET ZÁTĚŽE',
      'STRIDE RECOIL & STIFFNESS': 'ELASTICKÝ ODRAZ KROKU A TUHOST',
      'SWEAT SODIUM LOSS & OSMOTIC BALANCE':
          'ZTRÁTY SODÍKU POTEM & OSMOTICKÁ ROVNOVÁHA',
      'SYNC RUN RESILIENCY RATIO': 'SYNCHRONIZOVAT POMĚR ODOLNOSTI BĚHU',
      'SYNCHRONIZACE:': 'SYNCHRONIZACE:',
      'SYNCHRONIZOVAT GENOM': 'SYNCHRONIZOVAT GENOM',
      'SYNERGIE +20%': 'SYNERGIE +20%',
      'Saturace myoglobinu': 'Saturace myoglobinu',
      'Save': 'Uložit',
      'Save changes': 'Uložit změny',
      'Save habit': 'Uložit návyk',
      'Save surface preset': 'Uložit předvolbu povrchu',
      'Save today\\\'s check-in': 'Uložit dnešní check-in',
      'Scenario Planner': 'Plánovač scénářů',
      'Season Progress': 'Průběh sezóny',
      'Section': 'Sekce',
      'See when a change starts working, not just whether it sounds smart.':
          'Uvidíš, kdy změna začne fungovat, ne jen to, jestli zní chytře.',
      'See which blocks are productive fatigue and which are just nervous-system expense.':
          'Zjisti, které bloky jsou produktivní únava a které jsou jen zátěž pro nervovou soustavu.',
      'Sektor A: Vstup': 'Sektor A: Vstup',
      'Send to calendar': 'Odeslat do kalendáře',
      'Send to creator mode': 'Poslat do režimu tvůrce',
      'Set the direction once so the app can feel like a daily athlete system instead of a generic dashboard.':
          'Nastav směr jednou, aby aplikace působila jako denní systém pro atleta, ne jako obecný dashboard.',
      'Seznam.cz': 'Seznam.cz',
      'Share': 'Sdílet',
      'Share athlete card': 'Sdílet kartu atleta',
      'Share customized PNG': 'Sdílet upravené PNG',
      'Show how much real recovery room the day still has left.':
          'Ukaž, kolik skutečného prostoru pro regeneraci dnu ještě zbývá.',
      'Show how tight the safe decision boundary really is.':
          'Ukaž, jak úzká je ve skutečnosti bezpečná hranice rozhodnutí.',
      'Show when confidence is likely to come back, not just what to do next.':
          'Ukáže, kdy se ti sebedůvěra nejspíš vrátí, ne jen co dělat dál.',
      'Show where the day is worth spending strain and where it is too expensive.':
          'Ukázat, kde se během dne vyplatí investovat zátěž a kde je to příliš drahé.',
      'Show why the chosen move beat the next-best path.':
          'Ukaž, proč zvolený krok předčil druhou nejlepší cestu.',
      'Simulate DB Outage (Degraded Mode)':
          'Simulovat výpadek DB (degradovaný režim)',
      'Sleep Command Center': 'Spánek a regenerace',
      'Sleep & Circadian Rhythm': 'Spánek a cirkadiánní rytmus',
      'Sleep Architecture': 'Architektura spánku',
      'Biomarkers & Lab Records': 'Biomarkery a laboratorní výsledky',
      'Health Records': 'Zdravotní záznamy',
      'Starter Lab Panels': 'Výchozí laboratorní panely',
      'Priority Biomarkers': 'Prioritní biomarkery',
      'Biomarker Trends': 'Trendy biomarkerů',
      'Circadian Wake Anchor': 'Cirkadiánní kotva buzení',
      'Sleep Metrics': 'Metriky spánku',
      'Sleep Schedule': 'Rozvrh spánku',
      'Recovery Insights': 'Poznatky o regeneraci',
      'Training Focus': 'Tréninkové zaměření',
      'PLANNED SESSIONS': 'PLÁNOVANÉ TRÉNINKY',
      'ACTIVE DAYS': 'AKTIVNÍ DNY',
      'Sleep should protect tomorrow, not just explain yesterday.':
          'Spánek má chránit zítřek, ne jen vysvětlovat včerejšek.',
      'Smart Wake Flexibility': 'Flexibilita chytrého buzení',
      'Social signal that actually improves behaviour.':
          'Sociální signál, který skutečně zlepšuje chování.',
      'Some command layers are temporarily unavailable, so the deck is showing the most reliable surfaces first.':
          'Některé velitelské vrstvy jsou dočasně nedostupné, takže se nejdřív zobrazují ty nejspolehlivější části panelu.',
      'Sponsor contract has ended — find a new deal!':
          'Smlouva se sponzorem skončila — najdi si nový kontrakt!',
      'Sports Intelligence': 'Sportovní inteligence',
      'Sports Scientist': 'Sportovní vědec',
      'Stable': 'Stabilní',
      'Start My Athlete System': 'Spustit můj atletický systém',
      'Stats History': 'Historie statistik',
      'Stats should read like a live performance identity, not a debug panel. This is the shape of the athlete your real training is feeding into.':
          'Statistiky se mají číst jako živá výkonnostní identita, ne jako debug panel. Takhle vypadá atlet, do kterého se propisuje tvůj skutečný trénink.',
      'Story Export': 'Export do story',
      'Strain Spend Map': 'Mapa výdeje zátěže',
      'Strava App (Telefon GPS)': 'Aplikace Strava (GPS telefonu)',
      'Streak': 'Série',
      'Stress Cost Allocator': 'Rozdělovač nákladů stresu',
      'Stryd Footpod (Akcelerometr)': 'Stryd Footpod (akcelerometr)',
      'Submit to review inbox': 'Odeslat do schránky ke kontrole',
      'Suggested ticket': 'Navržený tiket',
      'Support signals': 'Podpůrné signály',
      'Surface payload bridge': 'Most dat pro widgety',
      'Surfaces that show the right thing first.':
          'Obrazovky, které ukážou to podstatné jako první.',
      'Swipe through the workouts the coach thinks matter most right now.':
          'Projeď si tréninky, které trenér teď považuje za nejdůležitější.',
      'Symptomy a pocity': 'Příznaky a pocity',
      'Synchronizace Live Activity s OS...':
          'Synchronizace Live Activity s OS...',
      'Syndicate Domination': 'Nadvláda syndikátu',
      'TEAM RECORD': 'TÝMOVÝ REKORD',
      'TENASCIN-C / FN:': 'TENASCIN-C / FN:',
      'TITIN TUHOST (k):': 'TUHOST TITINU (k):',
      'TOTAL TIME': 'CELKOVÝ ČAS',
      'TRANSKRIPTY': 'TRANSKRIPTY',
      'TRANSVERSUS TENZE:': 'TRANSVERSUS TENZE:',
      'TREND GLYKEMIE': 'TREND GLYKEMIE',
      'TROPONIN-C VAZBA:': 'TROPONIN-C VAZBA:',
      'TYP DOPADU (VOLBA PRO SIMULACI):': 'TYP DOPADU (VOLBA PRO SIMULACI):',
      'Talent Trees': 'Stromy talentů',
      'Tap any floating screen node above to preview details.':
          'Klepni nahoře na libovolný plovoucí uzel obrazovky a zobraz si detaily.',
      'Tap anywhere to dismiss': 'Klepnutím kamkoli zavřeš',
      'Target': 'Cíl',
      'Test your versatility in the ultimate track & field multi-event competition.':
          'Otestuj svou všestrannost v tom nejnáročnějším atletickém víceboji.',
      'The Wake Anchor acts as a circadian rhythm stabilizer. By setting a fixed wake-up anchor, you align your body\\\'s biological clock, which stabilizes melatonin release, makes sleep onset easier, and increases sleep efficiency.':
          'Kotva probuzení funguje jako stabilizátor cirkadiánního rytmu. Když si nastavíš pevnou kotvu probuzení, sladíš své biologické hodiny, což stabilizuje uvolňování melatoninu, usnadní usínání a zvýší efektivitu spánku.',
      'The academy should turn technique, pacing, fuel timing and recovery into repeatable defaults, not passive reading.':
          'Akademie má z techniky, tempa, načasování paliva a regenerace udělat opakovatelný standard, ne pasivní čtení.',
      'The companion should keep the last days before the race tight: fewer tabs, clearer cues, and one calmer path into execution.':
          'Průvodce má udržet poslední dny před závodem sevřené: méně záložek, jasnější pokyny a jedna klidnější cesta k provedení.',
      'The following features have recorded 0 events and can be pruned or prioritized for retention campaigns:':
          'Následující funkce zaznamenaly 0 událostí a lze je odstranit nebo upřednostnit pro retenční kampaně:',
      'The goal is not more cards. The goal is one readable season arc: target, load, recovery windows and the next pressure point.':
          'Cílem nejsou další karty. Cílem je jeden čitelný oblouk sezóny: cíl, zátěž, okna regenerace a další bod tlaku.',
      'The same improved engine as in activities, but reading your full profile history.':
          'Stejný vylepšený engine jako u aktivit, ale čte celou historii tvého profilu.',
      'This center should tell you what to do next, not just describe your state.':
          'Tohle centrum ti má říct, co dělat dál, ne jen popsat tvůj stav.',
      'This command layer is intentionally short-form: the resource should be something you can actually use today, not something that lives in backlog guilt.':
          'Tahle velitelská vrstva je záměrně stručná: zdroj má být něco, co dnes opravdu použiješ, ne něco, co jen leží v backlogu a dělá ti výčitky.',
      'This hub is stronger than a normal badge page because it shows active runway, momentum, and the next unlock path across training, nutrition, and habits at the same time.':
          'Tenhle hub je silnější než běžná stránka s odznaky, protože zároveň ukazuje aktivní rezervu, momentum a další cestu k odemykání napříč tréninkem, výživou a návyky.',
      'This layer makes your app feel coached without paying for AI: daily control, weekly consistency, recovery friction, and behavioural follow-through in one place.':
          'Tahle vrstva dodá tvé aplikaci pocit trenérského vedení bez placení za AI: denní kontrola, týdenní konzistence, tření v regeneraci a dotažení chování na jednom místě.',
      'This screen turns raw health-store samples into recovery context, hidden load, and trend structure instead of isolated numbers.':
          'Tahle obrazovka mění surové vzorky z health store na kontext regenerace, skrytou zátěž a strukturu trendů místo izolovaných čísel.',
      'Ticket board': 'Nástěnka tiketů',
      'Time': 'Čas',
      'Timeline': 'Časová osa',
      'Today': 'Dnes',
      'Today\\\'s operating habits': 'Dnešní provozní návyky',
      'Toggles client-side and server-side fallback resilience mechanisms.':
          'Přepíná záložní mechanismy odolnosti na straně klienta i serveru.',
      'Tracked meet lanes': 'Sledované dráhy na závodech',
      'Training rhythm': 'Rytmus tréninku',
      'Translace myofibril': 'Translace myofibril',
      'Trust Arbitration': 'Arbitráž důvěry',
      'Turn replay into defaults, not just hindsight.':
          'Ze záznamu udělej výchozí nastavení, ne jen pohled zpět.',
      'Turn thin evidence into a safe operating mode, not confused hesitation.':
          'Ze slabých dat udělej bezpečný provozní režim, ne zmatené váhání.',
      'UNUSED FEATURES (PRUNING OPPORTUNITIES)':
          'NEPOUŽÍVANÉ FUNKCE (PŘÍLEŽITOSTI K PROŘEZÁNÍ)',
      'UPGRADOVAT': 'UPGRADOVAT',
      'Unfollow': 'Přestat sledovat',
      'Use this as a runway, not a second brain. The goal is to reduce friction before the race, not create more browsing.':
          'Ber to jako rozjezdovou dráhu, ne jako druhý mozek. Cílem je snížit tření před závodem, ne přidat další proklikávání.',
      'VAGUS RESET COMPLETED': 'VAGUS RESET DOKONČEN',
      'VDOT RACE PREDICTOR & ENVIRONMENTAL SHIFT':
          'VDOT PREDIKTOR ZÁVODŮ & KOREKCE NA PROSTŘEDÍ',
      'VE SLOTU': 'VE SLOTU',
      'VEGF-A SIGNALIZACE:': 'SIGNALIZACE VEGF-A:',
      'VENTILACE O2 (VO2 EKIV.)': 'VENTILACE O2 (VO2 EKIV.)',
      'VIZUALIZACE ANATOMIE': 'VIZUALIZACE ANATOMIE',
      'VO2 Max & Aerobic Threshold': 'VO2 Max & aerobní práh',
      'VSTOUPIT DO CYBER-RPG NEXUS': 'VSTOUPIT DO CYBER-RPG NEXUS',
      'VSTOUPIT DO KRUHU': 'VSTOUPIT DO KRUHU',
      'VSTOUPIT DO RAYDU': 'VSTOUPIT DO RAYDU',
      'OTEVŘÍT SQUAD ROSTER': 'OTEVŘÍT SQUAD ROSTER',
      'SPUSTIT ŠTAFETU': 'SPUSTIT ŠTAFETU',
      'SPUSTIT VÍCEBOJ': 'SPUSTIT VÍCEBOJ',
      'CO-OP CECHOVNÍ RAIDs & SOUBOJE': 'CO-OP CECHOVNÍ RAIDs & SOUBOJE',
      'AKTIVNÍ VÍKENDOVÝ BOSS': 'AKTIVNÍ VÍKENDOVÝ BOSS',
      'ÚTOČIT (1 km = 10 dmg)': 'ÚTOČIT (1 km = 10 dmg)',
      'PŘÍSPĚVKY CECHU': 'PŘÍSPĚVKY CECHU',
      'CECHOVNÍ VÁLKA (LIVE)': 'CECHOVNÍ VÁLKA (LIVE)',
      'Aktivní': 'Aktivní',
      'Neaktivní': 'Neaktivní',
      'Skóre': 'Skóre',
      'Kapitán': 'Kapitán',
      'Vyzyvatel': 'Vyzyvatel',
      'Pacemaker': 'Vodič (Pacemaker)',
      'Ultra Runner': 'Ultra Běžec',
      'Sprinter': 'Sprinter',
      'TÝMOVÝ SQUAD ROSTER': 'TÝMOVÝ SQUAD ROSTER',
      'PRÁVĚ BĚŽÍ': 'PRÁVĚ BĚŽÍ',
      'Naposledy aktivní': 'Naposledy aktivní',
      'Super poježdění, počasí vyšlo perfektně!':
          'Super poježdění, počasí vyšlo perfektně!',
      'Zítra dlouhý běh, kdo se přidá?': 'Zítra dlouhý běh, kdo se přidá?',
      'Super running! 👍': 'Super běh! 👍',
      'DAILY': 'DENNÍ',
      'WEEKLY': 'TÝDENNÍ',
      'Daily {completed}/{total}': 'Denní {completed}/{total}',
      'Weekly {completed}/{total}': 'Týdenní {completed}/{total}',
      '{count} to claim': '{count} k vyzvednutí',
      'Reset in {h}h {m}m': 'Obnova za {h}h {m}m',
      'Reset in {days} days': 'Obnova za {days} dní',
      'Hold race-ready body': 'Udržuj tělo připravené na závod',
      'Keep the fans moving': 'Udržuj fanoušky v pohybu',
      'Complete the weekly block': 'Dokonči týdenní blok',
      'Take first podium': 'Získej první pódium',
      'Secure podiums': 'Zajisti umístění na stupních vítězů',
      'Reach prestige checkpoint': 'Dosáhni kontrolního bodu prestiže',
      'CAREER HONORS': 'KARIÉRNÍ POCTY',
      'LEGENDARY': 'LEGENDÁRNÍ',
      'EPIC': 'EPICKÁ',
      'RARE': 'VZÁCNÁ',
      'COMMON': 'BĚŽNÁ',
      'RACING': 'ZÁVODĚNÍ',
      'MILESTONES': 'MILNÍKY',
      'PROGRESS': 'POSTUP',
      'Unlocked: {date}': 'Odemčeno: {date}',
      'NOT YET UNLOCKED': 'ZATÍM NEODEMČENO',
      'SEASON': 'SEZÓNA',
      'COMMUNITY': 'KOMUNITA',
      'COMPLETED': 'SPLNĚNO',
      'VYMAZAT': 'VYMAZAT',
      'Ventilace 110 L/min': 'Ventilace 110 L/min',
      'Version': 'Verze',
      'View details': 'Zobrazit detaily',
      'Voda (ml):': 'Voda (ml):',
      'Vyberte konverzaci...': 'Vyber konverzaci...',
      'WEEKLY BIOMETRICAL AURA CREATOR (WRAPPED)':
          'TÝDENNÍ TVŮRCE BIOMETRICKÉ AURY (WRAPPED)',
      'WEEKLY GUILD RAID BOSS ARENA': 'TÝDENNÍ ARÉNA CECHOVNÍHO BOSSE',
      'WELCOME BACK': 'VÍTEJ ZPÁTKY',
      'WOLFFOVA REMODELACE:': 'WOLFFOVA REMODELACE:',
      'WORLD RECORD': 'SVĚTOVÝ REKORD',
      'Waiting for live HTTP requests to populate latency metrics...':
          'Čeká se na živé HTTP požadavky, které naplní metriky latence...',
      'Wake Anchor & Circadian Stability':
          'Kotva probuzení a cirkadiánní stabilita',
      'Wake Anchor Time': 'Kotevní čas probuzení',
      'Wake first': 'Nejdřív se probudit',
      'Watch': 'Sledovat',
      'Watchlist carry': 'Přenos sledovaných',
      'Weekly Autopilot': 'Týdenní autopilot',
      'Weekly OS': 'Týdenní OS',
      'Welcome back,': 'Vítej zpátky,',
      'Welcome to RUNCYRA': 'Vítej v RUNCYRA',
      'What happens next': 'Co bude dál',
      'Whole recipe': 'Celý recept',
      'Why the center says this': 'Proč to centrum říká',
      'Why this profile matters': 'Proč na tomhle profilu záleží',
      'Widget Studio': 'Studio widgetů',
      'YOUR PROFILE': 'TVŮJ PROFIL',
      'You can compete in other events too, but your focus event gives +20% XP and faster stat growth.':
          'Závodit můžeš i v dalších disciplínách, ale tvoje hlavní disciplína dává +20% XP a rychlejší růst statistik.',
      'Your adaptive dashboard': 'Tvůj adaptivní přehled',
      'Your biology finally has a command layer.':
          'Tvoje biologie konečně má velitelskou vrstvu.',
      'Your name will appear in race broadcasts, leaderboards, and sponsor deals.':
          'Tvoje jméno se objeví v přenosech ze závodů, v žebříčcích a ve sponzorských smlouvách.',
      'ZAPNOUT': 'ZAPNOUT',
      'ZASTAVIT RESET TRENINK': 'ZASTAVIT RESET TRÉNINK',
      'Zen Coach': 'Zen trenér',
      'Zkusit znovu': 'Zkusit znovu',
      'Zone': 'Zóna',
      'days': 'dní',
      'mOsm / kg H2O': 'mOsm / kg H2O',
      'mTORC1 FOSFORYLACE:': 'mTORC1 FOSFORYLACE:',
      'min/km': 'min/km',
      'ml / kg / min': 'ml / kg / min',
      'mmol/L (Sarkoplazma)': 'mmol/L (Sarkoplazma)',
      'rDNA BIOGENEZE:': 'rDNA BIOGENEZE:',
      'ΔP = -3.5 mmHg': 'ΔP = -3.5 mmHg',
      '👹 LACTIC OVERLORD (LVL 3)': '👹 LAKTÁTOVÝ VLÁDCE (LVL 3)',
      '🧬 BIOMECHANIKA': '🧬 BIOMECHANIKA',
      'Build your\nnutrition system': 'Postav si\nsystém výživy',
      'The Wake Anchor acts as a circadian rhythm stabilizer. By setting a fixed wake-up anchor, you align your body\'s biological clock, which stabilizes melatonin release, makes sleep onset easier, and increases sleep efficiency.':
          'Kotva probuzení stabilizuje cirkadiánní rytmus. Pevným časem vstávání srovnáš biologické hodiny, čímž ustálíš vyplavování melatoninu, snáz usneš a zvýšíš efektivitu spánku.',
      'You have the right to:\n\n• Access your personal data\n• Correct inaccurate data\n• Delete your account and data\n• Export your data in a portable format\n• Opt out of certain data collection\n\nTo exercise these rights, please contact us through the app.':
          'Máš právo:\n\n• Získat přístup ke svým osobním údajům\n• Opravit nepřesné údaje\n• Smazat svůj účet i data\n• Exportovat svá data v přenositelném formátu\n• Odmítnout některé shromažďování údajů\n\nPro uplatnění těchto práv nás kontaktuj přes aplikaci.',
      'Explore the architecture and dependencies of Runcyra\'s 112+ modules.':
          'Prozkoumej architekturu a závislosti více než 112 modulů Runcyry.',
      'The game becomes stickier when today\'s season objectives are explicit instead of hidden inside scattered numbers.':
          'Hra drží pozornost líp, když jsou dnešní cíle sezóny vidět, ne schované v roztroušených číslech.',
      'Your data is stored securely using industry-standard encryption. We use AWS Serverless as our backend service provider, which maintains appropriate security certifications and protocols.\n\nYou can export or delete your data at any time through the app settings.':
          'Tvoje data jsou uložena bezpečně a šifrována podle běžných oborových standardů. Jako poskytovatele backendu používáme AWS Serverless, který drží odpovídající bezpečnostní certifikace a postupy.\n\nData můžeš kdykoli exportovat nebo smazat v nastavení aplikace.',
      'Here\'s what happened': 'Co se stalo',
      'This section hit a snag.\nTry again in a moment.':
          'Tuhle část se nepodařilo načíst.\nZkus to za chvíli znovu.',
      'LET\'S GO': 'JDEME NA TO',
      'To use certain features of the App, you may need to create an account. You are responsible for:\n\n• Maintaining the confidentiality of your login credentials\n• All activities that occur under your account\n• Notifying us immediately of any unauthorized use\n\nWe reserve the right to suspend or terminate accounts that violate these terms.':
          'K využití některých funkcí aplikace si možná budeš muset vytvořit účet. Odpovídáš za:\n\n• Utajení svých přihlašovacích údajů\n• Veškerou činnost pod svým účtem\n• Okamžité nahlášení neoprávněného použití\n\nVyhrazujeme si právo pozastavit nebo zrušit účty, které tyto podmínky porušují.',
      'Open the lab and health vault so recovery decisions can lean on longer-horizon biological context, not only today\'s live device signals.':
          'Otevři laboratoř a zdravotní trezor, ať se rozhodnutí o regeneraci opírají o delší biologický kontext, ne jen o dnešní živé signály ze zařízení.',
      'Today\'s operating habits': 'Dnešní provozní návyky',
      'Save today\'s check-in': 'Uložit dnešní check-in',
      'We collect information you provide directly to us, such as:\n\n• Account information (name, email, profile picture)\n• Training data (activities, routes, heart rate, pace, elevation)\n• Equipment information (shoes, bikes)\n• Personal records and achievements\n\nWe also collect data from connected services like Strava, including your activities and performance metrics.':
          'Shromažďujeme údaje, které nám poskytneš přímo, například:\n\n• Údaje o účtu (jméno, e-mail, profilový obrázek)\n• Tréninková data (aktivity, trasy, tepová frekvence, tempo, převýšení)\n• Údaje o vybavení (boty, kola)\n• Osobní rekordy a úspěchy\n\nData získáváme také z propojených služeb, jako je Strava, včetně tvých aktivit a výkonnostních metrik.',
      'Simulate Tomorrow\'s Workout': 'Simulovat zítřejší trénink',
      'We use the information we collect to:\n\n• Provide, maintain, and improve our services\n• Track your training progress and performance\n• Calculate training zones, streaks, and achievements\n• Sync data with connected third-party services\n• Send you notifications about your training\n• Ensure data accuracy and security':
          'Shromážděné údaje používáme k tomu, abychom:\n\n• Poskytovali, udržovali a zlepšovali naše služby\n• Sledovali tvůj tréninkový pokrok a výkon\n• Počítali tréninkové zóny, série a úspěchy\n• Synchronizovali data s propojenými službami třetích stran\n• Posílali ti oznámení o tréninku\n• Zajistili přesnost a bezpečnost dat',
      'The App provides fitness tracking and analytics tools. While we strive to ensure data accuracy, we cannot guarantee the precision of all measurements (heart rate, pace, distance, elevation, etc.). Use the data as a reference tool, not as medical or professional advice.\n\nConsult with qualified professionals for training programs, health assessments, or any medical concerns.':
          'Aplikace poskytuje nástroje pro sledování kondice a analytiku. I když usilujeme o přesnost dat, nemůžeme zaručit přesnost všech měření (tepová frekvence, tempo, vzdálenost, převýšení atd.). Ber data jako referenci, ne jako lékařskou nebo odbornou radu.\n\nOhledně tréninkových plánů, zdravotních vyšetření nebo jakýchkoli zdravotních potíží se poraď s kvalifikovanými odborníky.',
      'You agree to use the App only for lawful purposes and in accordance with these Terms. You shall not:\n\n• Use the App in any way that violates applicable laws\n• Attempt to gain unauthorized access to any systems\n• Interfere with or disrupt the App or servers\n• Transmit any harmful code or malicious content\n• Impersonate any person or entity':
          'Zavazuješ se používat aplikaci pouze k zákonným účelům a v souladu s těmito podmínkami. Nesmíš:\n\n• Používat aplikaci způsobem, který porušuje platné zákony\n• Pokoušet se o neoprávněný přístup k jakýmkoli systémům\n• Zasahovat do aplikace či serverů nebo narušovat jejich chod\n• Šířit škodlivý kód nebo závadný obsah\n• Vydávat se za jinou osobu či subjekt',
      'Apply & Replan': 'Použít a přeplánovat',
      'COACH ENGINE': 'ENGINE KOUČE',
      'CONFIDENCE: 94%': 'SPOLEHLIVOST: 94 %',
      'Calculate': 'Spočítat',
      'Coaching Profile & Context': 'Trenérský profil a kontext',
      'Coaching Profile updated & synced. Plan is recalculating!':
          'Trenérský profil byl uložen a synchronizován. Plán se přepočítává!',
      'Edit Pace Zones': 'Upravit tempové zóny',
      'FINISHED': 'DOKONČENO',
      'FRESHNESS: LIVE': 'SVĚŽEST: ŽIVĚ',
      'Launch Module Now': 'Spustit modul',
      'Loading live secondary cues...': 'Načítám doplňkové signály...',
      'Max (slower)': 'Max (pomalejší)',
      'Min (faster)': 'Min (rychlejší)',
      'No matching actions or screens found.':
          'Žádné odpovídající akce ani obrazovky.',
      'No matching modules found.': 'Žádné odpovídající moduly.',
      'No modules found matching filters.':
          'Filtrům neodpovídají žádné moduly.',
      'Open achievements': 'Otevřít úspěchy',
      'Open athletics board': 'Otevřít atletickou nástěnku',
      'Open career': 'Otevřít kariéru',
      'Open custom food': 'Otevřít vlastní potravinu',
      'Open event hub': 'Otevřít centrum závodů',
      'Open game challenges': 'Otevřít herní výzvy',
      'Open game stats': 'Otevřít herní statistiky',
      'Open live record': 'Otevřít živý záznam',
      'Open manual session': 'Otevřít ruční zadání tréninku',
      'Open meet lobby': 'Otevřít lobby závodu',
      'Open meet radar': 'Otevřít radar závodů',
      'Open physio rehab': 'Otevřít fyzio a rehabilitaci',
      'Open plan export': 'Otevřít export plánu',
      'Open post-session story': 'Otevřít příběh po tréninku',
      'Open race companion': 'Otevřít závodního průvodce',
      'Open recipe builder': 'Otevřít tvorbu receptu',
      'Open rhythm runner': 'Otevřít Rhythm Runner',
      'Open social feed': 'Otevřít sociální feed',
      'Open sponsor': 'Otevřít sponzora',
      'Open streak meaning': 'Otevřít význam série',
      'Open talent tree': 'Otevřít strom talentů',
      'Open training calendar': 'Otevřít tréninkový kalendář',
      'Open training plan': 'Otevřít tréninkový plán',
      'Open wellness detail': 'Otevřít detail wellness',
      'Pinned screen to top': 'Obrazovka připnuta nahoru',
      'Recent activity data is loading...': 'Načítám poslední aktivity...',
      'Scientific Labs': 'Vědecké laboratoře',
      'Search modules...': 'Hledat moduly...',
      'Diagnostics': 'Diagnostika',
      'Neuro & Cog': 'Neuro a kognice',
      'Biometrics': 'Biometrika',
      'Physics & Gear': 'Fyzika a výbava',
      'Error loading athlete': 'Chyba při načítání atleta',
      'Search...': 'Hledat...',
      'System Health & Diagnostics': 'Stav systému a diagnostika',
      'Training zones': 'Tréninkové zóny',
      'Unpinned screen': 'Obrazovka odepnuta',
      'Visual Sitemap Explorer': 'Vizuální mapa adresáře',
      // Interpolated templates: trWith / trPlural placeholders, not
      // Dart interpolation — see TranslatableString.trWith.
      '+{amount} XP earned from a rewarded ad':
          '+{amount} XP získaných z odměněné reklamy',
      'Add to {meal}': 'Přidat do: {meal}',
      'Add {discipline} Record': 'Přidat rekord: {discipline}',
      'Are you sure you want to retire "{item}"?':
          'Opravdu chceš vyřadit „{item}“?',
      'Athlete watchlist quick action failed: {error}':
          'Rychlá akce seznamu sledovaných atletů selhala: {error}',
      'Cloud keys: {keys}': 'Klíče v cloudu: {keys}',
      'Cloud updated: {date}': 'Cloud aktualizován: {date}',
      'Coach command failed: {error}': 'Příkaz trenéra selhal: {error}',
      'Combo: x{count}': 'Kombo: x{count}',
      'Contains {discipline}': 'Obsahuje {discipline}',
      'Creator export failed: {error}': 'Export tvůrce selhal: {error}',
      'Current: {kcal} kcal': 'Aktuálně: {kcal} kcal',
      'Current: {phase}': 'Aktuální fáze: {phase}',
      'Decision for {date}. The coach is combining training data with your readiness check-in.':
          'Rozhodnutí pro {date}. Trenér kombinuje tréninková data s tvým check-inem připravenosti.',
      'Delete "{performance}" from {discipline}?':
          'Smazat „{performance}“ z disciplíny {discipline}?',
      'Diagnostics error: {error}': 'Chyba diagnostiky: {error}',
      'Edit {discipline} Record': 'Upravit rekord: {discipline}',
      'Edit {food}': 'Upravit {food}',
      'Error getting location: {error}': 'Chyba při zjišťování polohy: {error}',
      'Error loading data: {error}': 'Chyba při načítání dat: {error}',
      'Event hub quick action failed: {error}':
          'Rychlá akce v centru závodů selhala: {error}',
      'Fantasy quick action failed: {error}':
          'Rychlá akce ve fantasy se nepovedla: {error}',
      'First watch bonus unlocked: +{amount} XP. That was the premium day-1 reward.':
          'Bonus za první zhlédnutí odemčen: +{amount} XP. To byla prémiová odměna za první den.',
      'From Level {from} to Level {to}': 'Z úrovně {from} na úroveň {to}',
      'GPS Art: {mode}': 'GPS kresba: {mode}',
      'Goal: {target}g': 'Cíl: {target}g',
      'Google sign-in failed: {error}':
          'Přihlášení přes Google selhalo: {error}',
      'Hydration quick add failed: {error}':
          'Rychlé přidání hydratace selhalo: {error}',
      'Import failed: {error}': 'Import selhal: {error}',
      'Imported {n} activity|Imported {n} activities|Imported {n} activities':
          'Importována {n} aktivita|Importovány {n} aktivity|Importováno {n} aktivit',
      'LIVE REMINDER: {meet}': 'ŽIVÁ PŘIPOMÍNKA: {meet}',
      'Last successful sync: {date}': 'Poslední úspěšná synchronizace: {date}',
      'Last sync attempt: {time}': 'Poslední pokus o synchronizaci: {time}',
      'Last sync error: {error}': 'Chyba poslední synchronizace: {error}',
      'Level {level} • {rank}': 'Úroveň {level} • {rank}',
      'Loading {stadium}': 'Načítám {stadium}',
      'Logged {amount} ml hydration into Today.':
          'Zapsáno {amount} ml hydratace do sekce Dnes.',
      'Low {low}%  •  Moderate {moderate}%  •  High {high}%':
          'Nízká {low}%  •  Střední {moderate}%  •  Vysoká {high}%',
      'Member since {date}': 'Členem od {date}',
      'Mission forge failed: {error}': 'Vytvoření mise selhalo: {error}',
      'Most neglected right now: {discipline}.':
          'Nejvíc zanedbaná právě teď: {discipline}.',
      'New {imported} • Replaced {replaced} • Upgraded {upgraded} • Removed {removed}':
          'Nových {imported} • Nahrazeno {replaced} • Vylepšeno {upgraded} • Odstraněno {removed}',
      'Nutrients per {amount}{unit}': 'Živiny na {amount}{unit}',
      'Open conquest map • {reset}': 'Otevřít mapu dobývání • {reset}',
      'Place #{place} • {event}': '{place}. místo • {event}',
      'Quick add as {category} even if the exact database item is missing.':
          'Rychle přidej jako {category}, i když přesná položka v databázi chybí.',
      'Reset in {time}': 'Obnova za {time}',
      'Scanned item looks like {scanned}, but you are in {category}.':
          'Naskenovaná položka vypadá jako {scanned}, ale jsi v kategorii {category}.',
      'Selected reward slot {slot}': 'Vybraný slot odměny {slot}',
      'Show only matches for: {discipline}':
          'Zobrazit jen závody pro: {discipline}',
      'Started {time}': 'Začátek {time}',
      'Starts today at {time} in {venue}': 'Začíná dnes v {time} v {venue}',
      'Story export failed: {error}': 'Export story se nepovedl: {error}',
      'Success: {definition}': 'Úspěch: {definition}',
      'Supplement quick action failed: {error}':
          'Rychlá akce u doplňku selhala: {error}',
      'Sync done: {imported} new, {replaced} replaced, {upgraded} upgraded, {skipped} skipped, {duplicates} duplicates removed.':
          'Synchronizace hotová: {imported} nových, {replaced} nahrazených, {upgraded} vylepšených, {skipped} přeskočených, {duplicates} odstraněných duplicit.',
      'Sync failed: {error}': 'Synchronizace se nepovedla: {error}',
      'TOP RESULTS: {discipline}': 'NEJLEPŠÍ VÝSLEDKY: {discipline}',
      'This barcode is not in the nutrition database yet. You can still use it as a scanned {category} and log it immediately.':
          'Tento čárový kód zatím není v databázi výživy. I tak ho můžeš použít jako naskenovanou položku typu {category} a hned si ji zapsat.',
      'This estimate watches the activities you already have and every new one you add, but it currently needs steady running sessions with distance and time to calculate a reliable VO2max trend. Filtered activities in view: {count}.':
          'Tento odhad sleduje aktivity, které už máš, i každou novou, kterou přidáš, ale zatím potřebuje pravidelné běžecké tréninky se vzdáleností a časem, aby spočítal spolehlivý trend VO2max. Filtrované aktivity v zobrazení: {count}.',
      'Trap: {trap}': 'Past: {trap}',
      'Travel days before race: {days}': 'Dny cestování před závodem: {days}',
      'You already earned {xp} XP today by supporting the game.':
          'Dnes máš díky podpoře hry už {xp} XP.',
      'Zone {zone}: {description}': 'Zóna {zone}: {description}',
      '{amount} ml remaining to target': 'Do cíle zbývá {amount} ml',
      '{athlete} already has enough live proof to turn progress into social output.':
          '{athlete} už má dost živých důkazů, aby se pokrok proměnil v obsah na sítě.',
      '{athlete} is one of the live names shaping the {discipline} story right now. This is exactly the kind of athletics signal worth tracking and sharing.':
          '{athlete} patří mezi jména, která právě teď utvářejí příběh disciplíny {discipline}. Přesně takový atletický signál stojí za to sledovat a sdílet.',
      '{athlete} owns the current spotlight lead with {mark} from {venue}. Reopening this board should feel like checking a live athletics cover, not a static table.':
          '{athlete} vede aktuální žebříček výkonem {mark} ({venue}). Otevřít tuhle tabulku má působit jako živá atletická titulka, ne statický seznam.',
      '{body}\\n\\nThis zone is available in safe mode while the advanced 3D world is being stabilized.':
          '{body}\\n\\nTahle zóna je dostupná v bezpečném režimu, dokud se pokročilý 3D svět stabilizuje.',
      '{claimed}/{total} claimed': '{claimed}/{total} vyzvednuto',
      '{count} today': '{count} dnes',
      '{distance} km total': '{distance} km celkem',
      '{name} Performance Lab': '{name} – výkonnostní laboratoř',
      '{n} active zone|{n} active zones|{n} active zones':
          '{n} aktivní zóna|{n} aktivní zóny|{n} aktivních zón',
      '{n} creator-ready surface|{n} creator-ready surfaces|{n} creator-ready surfaces':
          '{n} formát připravený pro tvorbu|{n} formáty připravené pro tvorbu|{n} formátů připravených pro tvorbu',
      '{n} day|{n} days|{n} days': '{n} den|{n} dny|{n} dní',
      '{n} discipline scheduled|{n} disciplines scheduled|{n} disciplines scheduled':
          '{n} naplánovaná disciplína|{n} naplánované disciplíny|{n} naplánovaných disciplín',
      '{n} idea|{n} ideas|{n} ideas': '{n} nápad|{n} nápady|{n} nápadů',
      '{n} more capability is mapped in this domain.|{n} more capabilities are mapped in this domain.|{n} more capabilities are mapped in this domain.':
          'V této oblasti je namapována ještě {n} schopnost.|V této oblasti jsou namapovány ještě {n} schopnosti.|V této oblasti je namapováno ještě {n} schopností.',
      '{n} pick|{n} picks|{n} picks': '{n} tip|{n} tipy|{n} tipů',
      '{n} roadmap capability|{n} roadmap capabilities|{n} roadmap capabilities':
          '{n} funkce v plánu|{n} funkce v plánu|{n} funkcí v plánu',
      '{n} saved story|{n} saved stories|{n} saved stories':
          '{n} uložený článek|{n} uložené články|{n} uložených článků',
      '{n} session|{n} sessions|{n} sessions':
          '{n} trénink|{n} tréninky|{n} tréninků',
      '{n} tracked athlete|{n} tracked athletes|{n} tracked athletes':
          '{n} sledovaný atlet|{n} sledovaní atleti|{n} sledovaných atletů',
      '{percent}% of calorie goal': '{percent} % kalorického cíle',
      '{performance} • Prestige {prestige} • Fans {fans}':
          '{performance} • Prestiž {prestige} • Fanoušci {fans}',
      '{progress}/{target} progress': 'Postup {progress}/{target}',
      '{rival} sits {gap} with OVR {ovr} and {xp} XP. Close the gap by converting training sessions into race-ready output.':
          '{rival} je {gap} s OVR {ovr} a {xp} XP. Zmenši odstup tím, že tréninky proměníš ve výkon připravený na závod.',
      '{title} • {current}/{target} • {participants} athletes':
          '{title} • {current}/{target} • {participants} atletů',
      '{unlocked} / {total} badges unlocked':
          '{unlocked} / {total} odznaků odemčeno',
      '{unlocked} / {total} unlocked': '{unlocked} / {total} odemčeno',
      '{venue} • {surface} • travel {days} d':
          '{venue} • {surface} • cesta {days} d',
      '{zone} held {percentage}% of the session.':
          'Na zónu {zone} připadá {percentage}% tréninku.',
      '+{coins} coins/week · {bonus}% XP':
          '+{coins} mincí/týden · {bonus} % XP',
      '+{percent}% stres': '+{percent}% stres',
      '3D HOLOSCAN x{scale}': '3D HOLOSKEN x{scale}',
      'A deeper read of your last {n} day.|A deeper read of your last {n} days.|A deeper read of your last {n} days.':
          'Hlubší pohled na tvůj poslední {n} den.|Hlubší pohled na tvé poslední {n} dny.|Hlubší pohled na tvých posledních {n} dní.',
      'Active clients: {count}': 'Aktivní klienti: {count}',
      'Add your own context for {day}.{month}.{year} so score changes make more sense later.':
          'Přidej si vlastní kontext k datu {day}.{month}.{year}, ať pozdější změny skóre dávají větší smysl.',
      'BPM SPEED: x{multiplier}': 'BPM RYCHLOST: x{multiplier}',
      'COLLECTION {name}': 'KOLEKCE {name}',
      'Calibrating... {percent}%': 'Kalibruji... {percent}%',
      'Cyberspace Binaural Rhythm - {genre}':
          'Binaurální rytmus Cyberspace - {genre}',
      'DELTA WAVES: {amp} %': 'DELTA VLNY: {amp} %',
      'DNA Metylace (Me): {value}%': 'DNA metylace (Me): {value} %',
      'EXPORTUJI BIOMETRICKOU AURU: {percent}%':
          'EXPORTUJI BIOMETRICKOU AURU: {percent}%',
      'Exchange {leg} / {total}': 'Předávka {leg} / {total}',
      'FIDELITY INDEX: {value}%': 'INDEX VĚRNOSTI: {value}%',
      'GPS Route Attached: {distance} km, +{elevation} m elevation gain!':
          'GPS trasa přiložena: {distance} km, +{elevation} m převýšení!',
      'Hlasitost TTS asistenta: {volume}%':
          'Hlasitost TTS asistenta: {volume}%',
      'INDEX: {value}': 'INDEX: {value}',
      'Latest {latest} • best window {window}':
          'Poslední {latest} • nejlepší rozmezí {window}',
      'Load: {load}': 'Zátěž: {load}',
      'MATCHED @ {bpm} BPM': 'SLADĚNO @ {bpm} BPM',
      'MENTAL STAMINA: {percent}%': 'MENTÁLNÍ VÝDRŽ: {percent}%',
      'Monthly value: {amount}': 'Měsíční hodnota: {amount}',
      'Moving time: {duration}': 'Doba pohybu: {duration}',
      'Next: {meet}': 'Další: {meet}',
      'OSMOLALITA: {value} mOsm/kg': 'OSMOLALITA: {value} mOsm/kg',
      'Official timing cross-validation verified place {place} at exactly {time} seconds.':
          'Kontrola oficiální časomíry potvrdila {place}. místo v čase přesně {time} sekundy.',
      'Planned TSS: {tss}': 'Plánované TSS: {tss}',
      'RENDERING OVERLAY: {percent}%': 'RENDERUJI OVERLAY: {percent}%',
      'Receptor: {percent} %': 'Receptor: {percent} %',
      'Rychlost RNA-Pol II: {speed}x': 'Rychlost RNA-Pol II: {speed}x',
      'Season {season} · Week {week}': 'Sezóna {season} · týden {week}',
      'Season {season} · Week {week}/{total}':
          'Sezóna {season} · týden {week}/{total}',
      'Sektor padne za: {n} sekundu!|Sektor padne za: {n} sekundy!|Sektor padne za: {n} sekund!':
          'Sektor padne za: {n} sekundu!|Sektor padne za: {n} sekundy!|Sektor padne za: {n} sekund!',
      'Still missing: {signals}': 'Stále chybí: {signals}',
      'TARGET PACE: {pace} min/km': 'CÍLOVÉ TEMPO: {pace} min/km',
      'TOTAL: {hours} HRS': 'CELKEM: {hours} HOD',
      'Target count: {count}': 'Cílový počet: {count}',
      'Tomorrow: CTL {ctl} · ATL {atl} · TSB {tsb}{acwr}':
          'Zítra: CTL {ctl} · ATL {atl} · TSB {tsb}{acwr}',
      'Transkripce {gene}: {rate} tx/sec': 'Transkripce {gene}: {rate} tx/sec',
      'UV index: {value}': 'UV index: {value}',
      'VIRAL MOMENT: {reason}': 'VIRÁLNÍ MOMENT: {reason}',
      'Vliv frakce: {faction}': 'Vliv frakce: {faction}',
      'Vulnerability: {risk}%': 'Zranitelnost: {risk}%',
      'You are aligned as a {type} athlete today. Training stability is your core asset.':
          'Dnes jsi naladěný jako sportovec typu {type}. Stabilita tréninku je tvoje hlavní přednost.',
      '{angle}° pitch': '{angle}° sklon',
      '{base} base • {weighted} weighted': '{base} základ • {weighted} vážené',
      '{base}/100 base -> {weighted}/100 weighted':
          '{base}/100 základ -> {weighted}/100 s váhou',
      '{challenge} claimed! +{xp} XP  +{coins}🪙':
          '{challenge} vyzvednuto! +{xp} XP  +{coins}🪙',
      '{count} active clients · {focus}':
          'Aktivních klientů: {count} · {focus}',
      '{count} clients · {revenue}/mo': 'Klientů: {count} · {revenue}/měs',
      '{count} samples • last seen {lastSeen}':
          'Počet vzorků: {count} • naposledy {lastSeen}',
      '{driver} • {uplift}/100 expected uplift':
          '{driver} • {uplift}/100 očekávaný přínos',
      '{gain}/100 expected gain • {status}':
          '{gain}/100 očekávaný přínos • {status}',
      '{level} priority': 'Priorita {level}',
      '{minutes} min • {kcal} kcal • {protein} g protein':
          '{minutes} min • {kcal} kcal • {protein} g bílkovin',
      '{ms} ms airborne': '{ms} ms ve vzduchu',
      '{n} export|{n} exports|{n} exports':
          '{n} export|{n} exporty|{n} exportů',
      '{n} min|{n} mins|{n} mins': '{n} min|{n} min|{n} min',
      '{n} recent session is currently feeding this academy state.|{n} recent sessions are currently feeding this academy state.|{n} recent sessions are currently feeding this academy state.':
          '{n} nedávný trénink právě utváří stav akademie.|{n} nedávné tréninky právě utvářejí stav akademie.|{n} nedávných tréninků právě utváří stav akademie.',
      '{n} sekunda lag|{n} sekundy lag|{n} sekund lag':
          '{n} sekunda lag|{n} sekundy lag|{n} sekund lag',
      '{percent}% confidence': '{percent}% spolehlivosti',
      '{percent}% stabilita': '{percent}% stabilita',
      '{percent}% to goal': '{percent}% k cíli',
      '{phase} (Day {day})': '{phase} (den {day})',
      '{progress} • {count} athletes joined':
          '{progress} • zapojených atletů: {count}',
      '{ranks} · {slots} ve slotech': '{ranks} · {slots} ve slotech',
      '{score}/100 momentum': '{score}/100 dynamiky',
      '{state} recovery state': 'Stav regenerace: {state}',
      '{summary} Focus lane: {focus}.': '{summary} Zaměření: {focus}.',
      '{tier} tier · Based on your best personal record ({distance}m in {time})':
          'Úroveň {tier} · podle tvého nejlepšího osobního rekordu ({distance} m za {time})',
      '{type} energy in {event} with readiness {readiness}/100 and {fans} fans watching the climb.':
          'Energie typu {type} v disciplíně {event}, připravenost {readiness}/100 a {fans} fanoušků sleduje tvůj vzestup.',
      '{unlocked} OF {total} UNLOCKED': '{unlocked} Z {total} ODEMČENO',
      '{value}% RIZIKO': '{value}% RIZIKO',
      '{value}% efektivita': '{value}% efektivita',
      '{wins} wins · #{rank} national': '{wins} výher · #{rank} národně',
      'Level {from} to level {to}': 'Z úrovně {from} na úroveň {to}',
      '{body}\n\nThis zone is available in safe mode while the advanced 3D world is being stabilized.':
          '{body}\n\nTato zóna je dostupná v bezpečném režimu, dokud se pokročilý 3D svět nestabilizuje.',
      '{completed} / {total} MEETS DONE': '{completed} / {total} ZÁVODŮ HOTOVO',
      'Lane {lane}': 'Dráha {lane}',
      'Prestige {prestige}': 'Prestiž {prestige}',
      '{points} pts': '{points} b.',
      '{score}/100 load health': '{score}/100 stav zátěže',
      'Gap: {gap}': 'Mezera: {gap}',
      'Server Time: {time}': 'Čas serveru: {time}',
      '{date} • {slot} • {sport}': '{date} • {slot} • {sport}',
      'Test complete! Score: {score}': 'Test dokončen! Skóre: {score}',
      'Week {week}': 'Týden {week}',
      'Clients: {count}': 'Klienti: {count}',
      '{source} • {count} biomarkers': '{source} • biomarkery: {count}',
      '{count} IN BUFFER': '{count} V BUFFERU',
      '{n} Kudos|{n} Kudos|{n} Kudos': '{n} pochvala|{n} pochvaly|{n} pochval',
      'Log the signal for {date} so the coach can decide how aggressive today should be.':
          'Zaznamenej signál pro {date}, aby trenér mohl rozhodnout, jak náročný má dnešek být.',
      '{count} quality runs contributed to this estimate in {range}. The model now leans on your best recent valid efforts, so rebuilding fitness after a break should look more like a controlled rise instead of being flattened by easy days.':
          'Počet kvalitních běhů, které přispěly k tomuto odhadu ({range}): {count}. Model se teď opírá o tvé nejlepší nedávné platné výkony, takže návrat do formy po pauze by měl vypadat spíš jako řízený vzestup, místo aby ho srážely lehké dny.',
      'Why now: {reason}': 'Proč právě teď: {reason}',
      'Week {week} · {round} · {event}': 'Týden {week} · {round} · {event}',
      'Load: {load}%': 'Zátěž: {load}%',
      'EXPERT TIP: {tip}': 'TIP EXPERTA: {tip}',
      '{count} clients · {retention}': 'Klientů: {count} · {retention}',
      'Verdict updated to {verdict}.': 'Verdikt změněn na {verdict}.',
      'Time: {time}': 'Čas: {time}',
      '{n} Comment|{n} Comments|{n} Comments':
          '{n} komentář|{n} komentáře|{n} komentářů',
      '+{xp} XP (Nutrition & Resilience)': '+{xp} XP (Výživa a odolnost)',
      'Export failed: {error}': 'Export se nepovedl: {error}',
      'Edit {discipline} Power': 'Upravit výkon: {discipline}',
      'Athlete card export failed: {error}':
          'Export karty atleta selhal: {error}',
      '{name} Upgraded': 'Vylepšeno: {name}',
      'COACH — {phase}': 'TRENÉR — {phase}',
      'PRO TIP: {tip}': 'PROFI TIP: {tip}',
      '{score}/100 conversion health': '{score}/100 zdraví konverze',
      'Error saving configuration: {error}':
          'Chyba při ukládání konfigurace: {error}',
      'Time Saved: -{seconds}s': 'Ušetřený čas: -{seconds}s',
      '{phase} phase • {date}': 'Fáze {phase} • {date}',
      'Readiness: {title}': 'Připravenost: {title}',
      'Now Level {level}': 'Nyní úroveň {level}',
      '{delta} fans': '{delta} fanoušků',
      'Recommended: {type}': 'Doporučeno: {type}',
      'Predominant in: {duration}': 'Převládá v: {duration}',
      'Monthly price: {price}': 'Měsíční cena: {price}',
      'Exchange {number}': 'Předávka {number}',
      '{n} ad left today.|{n} ads left today.|{n} ads left today.':
          'Dnes zbývá {n} reklama.|Dnes zbývají {n} reklamy.|Dnes zbývá {n} reklam.',
      'Wind {wind}': 'Vítr {wind}',
      'Week {week} / 20': 'Týden {week} / 20',
      'Energy: {energy}%': 'Energie: {energy}%',
      '{n} call|{n} calls|{n} calls': '{n} volání|{n} volání|{n} volání',
      'State: {state}': 'Stav: {state}',
      'Lvl {level}': 'Úr. {level}',
      '{n} pt|{n} pts|{n} pts': '{n} bod|{n} body|{n} bodů',
      '{seconds}s ACTIVE': '{seconds}s AKTIVNÍ',
      'Remaining today: {n} ad. First reward = 50 XP, then 10 XP for the next five.|Remaining today: {n} ads. First reward = 50 XP, then 10 XP for the next five.|Remaining today: {n} ads. First reward = 50 XP, then 10 XP for the next five.':
          'Dnes zbývá {n} reklama. První odměna = 50 XP, potom 10 XP za dalších pět.|Dnes zbývají {n} reklamy. První odměna = 50 XP, potom 10 XP za dalších pět.|Dnes zbývá {n} reklam. První odměna = 50 XP, potom 10 XP za dalších pět.',
      '{value} Ratio': 'Poměr {value}',
      'Unlocked {date}': 'Odemčeno {date}',
      'National Rank: #{rank}': 'Národní pořadí: #{rank}',
      'Next unlock: {title}': 'Další odemčení: {title}',
      'Conversion score: {score}': 'Skóre konverze: {score}',
      'Deep Link ID: {id}': 'ID hlubokého odkazu: {id}',
      'TACTICAL BATTLEFIELD MAP: {district}':
          'TAKTICKÁ MAPA BOJIŠTĚ: {district}',
      'Prestige {value}': 'Prestiž {value}',
      '{event} · Week {week}': '{event} · týden {week}',
      'SEASON {season}': 'SEZÓNA {season}',
      '{n} tracked|{n} tracked|{n} tracked':
          '{n} sledovaný|{n} sledovaní|{n} sledovaných',
      '{window} · {count} participants': '{window} · účastníků: {count}',
      'Flow {level}/4': 'Intenzita {level}/4',
      'Failed to set degradation simulation: {error}':
          'Nastavení simulace degradace selhalo: {error}',
      'RANK: #{rank}': 'POŘADÍ: #{rank}',
      '{n} module|{n} modules|{n} modules': '{n} modul|{n} moduly|{n} modulů',
      'Bonus: {bonus}': 'Bonus: {bonus}',
      'START SEASON {season}': 'SPUSTIT SEZÓNU {season}',
      'Use "{query}"': 'Použít "{query}"',
      'Target: {value}': 'Cíl: {value}',
      'Cycle log updated: {symptom}': 'Záznam cyklu aktualizován: {symptom}',
      'REPLAY RESULT: {code}': 'VÝSLEDEK OPAKOVÁNÍ: {code}',
      'Wind: {value} m/s': 'Vítr: {value} m/s',
      'Day card export failed: {error}': 'Export denní karty selhal: {error}',
      'Last auto-replan trigger: {time}':
          'Poslední spuštění automatického přeplánování: {time}',
      'SEASON {season} CALENDAR': 'KALENDÁŘ SEZÓNY {season}',
      'Injury: {status} — performance penalty applies':
          'Zranění: {status} — platí postih k výkonu',
      '{sensor} · connected {time}': '{sensor} · připojeno {time}',
      'Participants: {count}': 'Účastníci: {count}',
      'Replay failed: {error}': 'Přehrání selhalo: {error}',
      'fresh venue': 'čerstvý mítink',
      'latest mark': 'poslední výkon',
      'hot country': 'horká země',
      'dominant region': 'dominantní region',
      'top source': 'hlavní zdroj',
      'This is the freshest winning mark in the current filtered world.':
          'Tohle je nejčerstvější vítězný výkon v aktuálně filtrovaném světě.',
      'Fresh venue signal from {venue} keeps this list feeling alive instead of static.':
          'Čerstvý signál z mítinku v místě {venue} udržuje tento seznam živý namísto statického.',
      'Live Today': 'Dnes živě',
      'Tomorrow': 'Zítra',
      'Completed': 'Ukončeno',
      'T-{days} days': 'Za {days} dní',
      'Send meet alerts': 'Zasílat upozornění na závod',
      'Notify 1 hour before first discipline starts.':
          'Upozornit 1 hodinu před zahájením první disciplíny.',
      'Removed meet from event hub': 'Závod odebrán z centra závodů',
      'Added meet to event hub': 'Závod přidán do centra závodů',
      'Removed from athlete watchlist': 'Odebráno ze sledovaných atletů',
      'Added to athlete watchlist': 'Přidáno do sledovaných atletů',
      'Reminder alert set for this meet':
          'Upozornění na tento závod bylo nastaveno',
      'Removed reminder alert for this meet':
          'Upozornění na tento závod bylo zrušeno',
      'Lesson mastered': 'Lekce zvládnuta',
      'Mark mastered': 'Označit jako zvládnuto',
      'Mastered': 'Zvládnuto',
      'Drill now': 'Trénovat nyní',
      'Mastery check': 'Kontrola zvládnutí',
      'Focus {event}': 'Zaměření: {event}',
      '{completed}/{total} mastered': '{completed}/{total} zvládnuto',
      'Journey markers': 'Milníky sezóny',
      'Season checkpoints in view': 'Kontrolní body sezóny v přehledu',
      'Story mode': 'Příběhový mód',
      'Progress reads like one arc': 'Postup tvoří ucelený příběhový oblouk',
      '{n} marker|{n} markers|{n} markers':
          '{n} milník|{n} milníky|{n} milníků',
      'Primary': 'Hlavní metrika',
      'Secondary': 'Vedlejší metrika',
      'Countdown': 'Odpočet',
      'Race pressure window': 'Závodní časové okno',
      'Mental cue': 'Mentální kotva',
      'Keep the execution simple': 'Udržuj provedení přímočaré',
      'Conditions': 'Podmínky',
      'Pacing': 'Tempo závodu',
      'Surface system signals': 'Systémové signály ploch',
      'This is what makes the layer better than normal widgets: it is built around decision priority, not around mirroring app chrome.':
          'Tímto se vrstva odlišuje od běžných widgetů: je navržena podle priorit rozhodování, ne jako pouhá zmenšenina aplikace.',
      'Native surface export': 'Export nativních ploch',
      'This layer turns surface presets into widget-ready payloads for iOS storage, so the system is prepared for native widgets and watch surfaces instead of stopping at mock previews.':
          'Tato vrstva převádí předvolby ploch na data připravená pro iOS úložiště, takže systém podporuje nativní widgety a hodinky namísto pouhých statických náhledů.',
      'Waiting for first export': 'Čeká se na první export',
      'App Group ready': 'App Group připravena',
      'Local defaults fallback': 'Záložní lokální úložiště',
      'Export the current surface logic to native storage and make the widget layer operationally ready.':
          'Exportuje logiku ploch do nativního úložiště a připraví vrstvu widgetů k provozu.',
      'Storage': 'Úložiště',
      'Exported': 'Exportováno',
      '{exported}/{total} surfaces': '{exported}/{total} ploch',
      'Last sync': 'Poslední synchronizace',
      'Not exported yet': 'Zatím neexportováno',
      'Native Live Activity on Lockscreen (iOS Lockscreen)':
          'Nativní Live Activity na uzamčené obrazovce (iOS Lockscreen)',
      'Lockscreen Live Activity simulator. Choose a template, configure parameters, and sync it with your system via the export payload bridge.':
          'Simulátor živých aktivit pro uzamčenou obrazovku. Vyberte šablonu, nastavte parametry a synchronizujte ji s vaším systémem přes exportní payload bridge.',
      'Jet Lag window': 'Jet Lag okno',
      'Surface presets': 'Předvolby ploch',
      'Each preset is a previewable surface logic, not just a style tile. The value is in what signal gets promoted onto limited space.':
          'Každá předvolba představuje živou logiku plochy, nikoli pouhou grafickou dlaždici. Hodnota spočívá ve výběru klíčových signálů pro omezený prostor.',
      'Creator mode exports': 'Exporty v režimu tvůrce',
      'This is now a real creator workflow: render-ready athlete cards with direct share/export actions for IG and TikTok-native surfaces.':
          'Plnohodnotný tvůrčí postup: karty sportovců připravené k vykreslení s přímým exportem pro Instagram a TikTok.',
      'Headline': 'Nadpis',
      'Preparing export...': 'Příprava exportu...',
      'Share creator surface': 'Sdílet kartu tvůrce',
      'Instagram Story': 'Instagram Story',
      'HALO BLUR (GLOW)': 'ROZOSTŘENÍ HALO (GLOW)',
      'GLASS OPACITY': 'PRŮHLEDNOST SKLA',
      'METRIC FONT SIZE': 'VELIKOST PÍSMA METRIKY',
      'THEME ACCENT COLOR': 'TÉMATICKÁ BARVA',
      'Preset name': 'Název předvolby',
      'Surface type': 'Typ plochy',
      'Secondary label': 'Sekundární popisek',
      'Priority label': 'Prioritní štítek',
      'Native payload exported for {count} surfaces.':
          'Nativní data exportována pro {count} ploch.',
      'Native payload export completed.': 'Export nativních dat dokončen.',
      'Tomorrow protection': 'Ochrana zítřejšího dne',
      'Open nutrition': 'Otevřít výživu',
      'Open recovery': 'Otevřít regeneraci',
      'Running Calculator & Zones': 'Běžecká kalkulačka & zóny',
      'Runner': 'Běžec',
      'Durable engine': 'Vytrvalostní základ',
      'Build consistency': 'Budovat pravidelnost',
      'Determine your VDOT index from a reference run and get instant training zones and estimated race times. The calculator automatically adjusts (slows) paces depending on heat and altitude.':
          'Určete svůj VDOT index z referenčního běhu a získejte okamžité tréninkové zóny a odhadované časy. Kalkulátor automaticky upravuje (zpomaluje) tempa v závislosti na horku a nadmořské výšce.',
      'PACE ADJUSTMENT SHIFT': 'KOREKČNÍ POSUN BĚŽECKÝCH TEMP',
      'OPTIMAL CLIMATE': 'OPTIMÁLNÍ KLIMA',
      'CAUSED SLOWDOWN: +{pct}%': 'ZPŮSOBENÉ ZPOMALENÍ: +{pct}%',
      '5K BENCHMARK TIME': 'REFERENČNÍ ČAS NA 5 KM',
      'Revert to my actual effort': 'Vrátit na můj skutečný výkon',
      'AMBIENT AIR TEMPERATURE (°C)': 'OKOLNÍ TEPLOTA VZDUCHU (°C)',
      'TRAINING ALTITUDE (M)': 'NADMOŘSKÁ VÝŠKA TRÉNINKU (M)',
      'YOUR DANIELS VDOT INDEX': 'TVŮJ DANIELS VDOT INDEX',
      'High correlation with VO2 Max': 'Vysoká korelace s VO2 Max',
      'TRAINING PACES & PACE ZONES': 'TRÉNINKOVÉ RYTMY A TEMPOVÉ ZÓNY',
      'RACE TIME PREDICTIONS': 'PREDIKCE ČASŮ NA OSTATNÍ ZÁVODY',
      'WEATHER & CLIMATE RECOMMENDATION': 'METODICKÉ DOPORUČENÍ K POČASÍ',
      'RACE TACTICS & GHOST RUNNER': 'TAKTIKA ZÁVODU & GHOST RUNNER',
      'PACING STRATEGY': 'STRATEGIE TEMPA',
      'TACTICS & FUELING PLAN': 'TAKTIKA & VÝŽIVOVÝ PLÁN',
      'KM SPLITS BREAKDOWN': 'KILOMETROVÝ ROZPIS TEMPA',
      'START GHOST RUNNER': 'SPUSTIT GHOST RUNNER',
      'Close tactics': 'Zavřít taktiku',
      'TARGET TIME': 'CÍLOVÝ ČAS',
      'POWER (EST)': 'VÝKON (ODHAD)',
      'AUTONOMOUS AI TRAINING ASSISTANT': 'AUTONOMNÍ AI TRÉNINKOVÝ ASISTENT',
      'OPTIMAL STRAIN': 'OPTIMÁLNÍ ZÁTĚŽ',
      'ACTIVE RECOVERY': 'AKTIVNÍ OBNOVA',
      'REDUCED STRAIN': 'REDUKOVANÁ ZÁTĚŽ',
      'INPUT METABOLIC SIGNALS': 'VSTUPNÍ METABOLICKÉ SIGNÁLY',
      'Muscle / Physical Strain (Garmin HRV)':
          'Svalová / Fyzická zátěž (Garmin HRV)',
      'Subjective Mental Strain (Stress)': 'Subjektivní mentální zátěž (Stres)',
      'CNS Cognitive Fatigue (Stroop Test)':
          'CNS Kognitivní únava (Stroop Test)',
      'APPROVE & ADAPT PLAN': 'SCHVÁLIT A ADAPTOVAT PLÁN',
      'AI Autopilot successfully adapted the weekly plan. Strain Budget set to {budget}.':
          '🤖 AI Autopilot úspěšně adaptoval týdenní plán. Strain Budget nastaven na {budget}.',
      'NEXT-DAY READINESS (PREDICTOR)': 'ZÍTŘEJŠÍ PŘIPRAVENOST (READINESS)',
      'Ready for load': 'Připraven na zátěž',
      'Slightly fatigued': 'Lehce unavený',
      'Caution needed': 'Potřeba opatrnosti',
      'Rest required': 'Nutný odpočinek',
      'Show calculation factors ({count})':
          'Zobrazit faktory výpočtu ({count})',
      'LOAD RATIO (ACWR)': 'POMĚR ZÁTĚŽE (ACWR)',
      'NOT ENOUGH DATA YET': 'ZATÍM MÁLO DAT',
      'MICROCYCLE STORY': 'PŘÍBĚH MIKROCYKLU',
      'WEEKLY AI REPORT': 'TÝDENNÍ REPORT AI',
      'MONTHLY SUMMARY': 'MĚSÍČNÍ SUMMARY',
      'START CHAT WITH AI COACH': 'SPUSTIT CHAT S AI KOUČEM',
      'Not enough data yet': 'Zatím málo dat',
      'Under-training': 'Podtrénování',
      'Optimal Sweet Spot': 'Optimální sweet spot',
      'High Injury Risk': 'Vysoké riziko zranění',
      'Over-training Danger Zone': 'Nebezpečná zóna přetrénování',
      'Easy Recovery': 'Lehká regenerace',
      'Tempo Session': 'Tempový trénink',
      'Extreme Threshold': 'Extrémní práh',
      'Active days': 'Aktivní dny',
      'Nutrition days': 'Dny výživy',
      'Longest streak': 'Nejdelší série',
      'Refresh streaks': 'Obnovit série',
      'Select activities': 'Vyberte aktivity',
      'Import {n} activities': 'Importovat {n} aktivit',
      'Voice Input': 'Hlasový vstup',
      'Processing...': 'Zpracovávám...',
      'New chat': 'Nový chat',
      'Ask your AI Coach': 'Zeptej se svého AI trenéra',
      'Ask anything about training zones, VO2max, nutrition, or recovery debt.':
          'Zeptej se na cokoliv ohledně zón zátěže, VO2max, stravy nebo regeneračního dluhu.',
      'Write a message...': 'Napište zprávu...',
      'Total Distance': 'Celková vzdálenost',
      'Sessions': 'Tréninky',
      'Record live activity': 'Zaznamenat aktivitu živě',
      'Track GPS, distance, pace or speed directly from your phone.':
          'Sledujte GPS, vzdálenost, tempo nebo rychlost přímo z telefonu.',
      'Add manually': 'Přidat ručně',
      'Log a completed workout with custom values.':
          'Zaznamenejte dokončený trénink s vlastními údaji.',
      'Import file': 'Importovat soubor',
      'Bring in GPX, FIT or TCX activity files.':
          'Nahrajte soubory aktivit ve formátu GPX, FIT nebo TCX.',
      'See what the latest session means before you stack the next load.':
          'Zjistěte význam posledního tréninku před přidáním další zátěže.',
      'Open streaks': 'Otevřít série',
      'Check whether discipline, protein or recovery is the live repeatable edge.':
          'Zkontrolujte, zda je disciplína, bílkoviny nebo regenerace vaší klíčovou výhodou.',
      'Track live': 'Měřit živě',
      'Add session': 'Přidat trénink',
      'Strava connected': 'Strava připojena',
      'Connect flow ready': 'Připraveno k propojení',
      'Weekly guardrails': 'Týdenní mantinely',
      'Latest readout': 'Poslední vyhodnocení',
      'Meaningful loop': 'Smysluplná smyčka',
      'Athletic reports': 'Atletické reporty',
      'Hide Map': 'Skrýt mapu',
      'Show Map': 'Zobrazit mapu',
      'Share performance card': 'Sdílet performance kartu',
      'Open overlay studio': 'Otevřít overlay studio',
      'Sharing...': 'Sdílím...',
      'Generate a clean shareable story card from this activity in seconds.':
          'Vygeneruj čistou sdílitelnou story kartu z této aktivity během pár sekund.',
      'Ideal for a PB run, race result, long run, or clean comeback post.':
          'Ideální pro osobní rekord, výsledek závodu, dlouhý běh nebo čistý comeback post.',
      'None': 'Nic',
      'Saving...': 'Ukládám...',
      'Selected': 'Vybráno',
      'Runs': 'Běhy',
      'ATHLETE WEALTH & STORE': 'SPORTOVNÍ TREZOR & OBCHOD',
      'Refresh balance': 'Obnovit zůstatek',
      'Purchase complete! 💎': 'Nákup dokončen! 💎',
      'You successfully purchased {title} (+{gems} 💎 and +{bonusCredits} EC). Your account has been updated.':
          'Úspěšně jste zakoupili {title} (+{gems} 💎 a +{bonusCredits} EC). Váš účet byl aktualizován.',
      'Purchase was cancelled or failed.': 'Nákup byl zrušen nebo se nezdařil.',
      'Reward credited: +{gems} 💎 and +{credits} EC!':
          'Odměna připsána: +{gems} 💎 a +{credits} EC!',
      'Failed to load video. Please try again later.':
          'Video se nepodařilo načíst. Zkuste to za chvíli.',
      'Not enough gems! You need at least {gems} 💎.':
          'Nedostatek diamantů! Potřebujete alespoň {gems} 💎.',
      'Exchanged {gems} 💎 for {credits} EC!':
          'Směněno {gems} 💎 za {credits} EC!',
      'Starter Pack already claimed.': 'Starter Pack byl již zakoupen.',
      'Starter Pack activated! ⚡️': 'Starter Pack aktivován! ⚡️',
      'You received 150 💎, 35,000 EC, and 1x Streak Shield. Your streak is safe!':
          'Získali jste 150 💎, 35 000 EC a 1x Mrazák série (Streak Shield). Vaše série tréninků je v bezpečí!',
      'Starter Pack purchase was cancelled.': 'Nákup Starter Packu byl zrušen.',
      'Not enough gems! You need {cost} 💎 for a Streak Shield.':
          'Nedostatek diamantů! Potřebujete {cost} 💎 pro Mrazák série.',
      'Streak Shield purchased! You have {count}x 🛡️':
          'Mrazák série zakoupen! Máte celkem {count}x 🛡️',
      'GREAT': 'SKVĚLÉ',
      'ELITE VIP ACTIVE': 'ELITE VIP AKTIVNÍ',
      'VIP MEMBERSHIP ACTIVE': 'VIP ČLENSTVÍ AKTIVNÍ',
      'STANDARD ACCOUNT': 'STANDARDNÍ ÚČET',
      'ELITE VIP 👑': 'ELITE VIP 👑',
      'OLYMPIC PRO': 'OLYMPIC PRO',
      'FREE ATHLETE': 'FREE ATLET',
      '25% Boutique Discount & VIP Status': '25% Boutique Sleva & VIP Status',
      '15% Boutique Discount & 3D Races': '15% Boutique Sleva & 3D Závody',
      'Unlock premium boutique discounts and 3D races':
          'Odemkni prémiové slevy v butiku a 3D závody',
      'Monthly sponsor dividend: +50,000 EC / +500 💎':
          'Měsíční sponzorská dividenda: +50 000 EC / +500 💎',
      'Weekly sponsor dividend: +25,000 EC / +50 💎':
          'Týdenní sponzorská dividenda: +25 000 EC / +50 💎',
      'Upgrade to Runcyra PRO or ELITE and get regular gems and coins.':
          'Upgraduj na Runcyra PRO nebo ELITE a získej pravidelné diamanty a mince.',
      'GET VIP MEMBERSHIP': 'ZÍSKAT VIP ČLENSTVÍ',
      'ENERGY CREDITS': 'ENERGY KREDITY',
      'DIAMOND GEMS': 'DIAMANTOVÉ DRAHOKAMY',
      'Daily Free Reward': 'Denní odměna zdarma',
      'Watch a video and get +5 💎 and +2,500 EC ({count} left today)':
          'Zhlédni video a získej +5 💎 a +2 500 EC ({count} zbývá dnes)',
      'WATCH': 'SLEDOVAT',
      'EXHAUSTED': 'VYČERPÁNO',
      'Olympic Starter Pack activated ✓ (Thank you for your support!)':
          'Olympijský Starter Pack aktivován ✓ (Děkujeme za podporu!)',
      'LIMITED OFFER': 'LIMITOVANÁ NABÍDKA',
      '-80% DISCOUNT': '-80% SLEVA',
      'Olympic Starter Pack ⚡️': 'Olympijský Starter Pack ⚡️',
      'Exclusive bundle for a rocket start and streak protection.':
          'Exkluzivní balíček pro raketový start a ochranu tvé běžecké série.',
      'Diamonds': 'Diamantů',
      'Energy EC': 'Energy EC',
      'Streak Shield': 'Mrazák série',
      'Originally {price}': 'Původně {price}',
      'GET FOR {price}': 'ZÍSKAT ZA {price}',
      'STREAK SHIELD 🛡️': 'MRAZÁK SÉRIE (STREAK SHIELD) 🛡️',
      'Running streak protection': 'Ochrana nepřerušené běžecké série',
      '{count}x IN STOCK': '{count}x V ZÁSOBĚ',
      'Missed a day due to illness or fatigue? The shield activates automatically and your streak stays intact.':
          'Vynechal jsi den z důvodu nemoci nebo únavy? Mrazák se automaticky aktivuje a tvoje série zůstane nedotčena.',
      'Price: ': 'Cena: ',
      'BUY FOR {gems} 💎': 'KOUPIT ZA {gems} 💎',
      'DIAMOND GEM VAULT 💎': 'TREZOR DIAMANTŮ: BALÍČKY 💎',
      'Official in-app purchases for immediate gear and recovery upgrades.':
          'Oficiální nákupy pro okamžité vylepšení výbavy a regenerace.',
      'Pouch of Diamonds': 'Váček diamantů',
      'Sack of Diamonds': 'Měšec diamantů',
      'Chest of Diamonds': 'Truhla diamantů',
      'Olympic Safe': 'Olympijský sejf',
      'MOST POPULAR': 'NEJOBLÍBENĚJŠÍ',
      'BEST VALUE': 'NEJVÝHODNĚJŠÍ',
      'VIP MAX': 'VIP MAX',
      '+{gems} 💎  |  +{credits} EC bonus':
          '+{gems} 💎  |  +{credits} EC bonus',
      'EXCHANGE: GEMS TO ENERGY': 'SMĚNÁRNA: DIAMANTY NA ENERGII',
      'Exchange 10 💎 for 15,000 EC': 'Směnit 10 💎 za 15 000 EC',
      'Instant conversion with no fees': 'Okamžitá konverze bez poplatku',
      'EXCHANGE': 'SMĚNIT',
      'ARSENAL': 'ARZENÁL',
      'Equipped gear': 'Nasazená výbava',
      'Missing {coins} for bundle {name}': 'Na komplet {name} ti chybí {coins}',
      'Purchased and equipped: {item}': 'Zakoupeno a nasazeno: {item}',
      'Daily deal — {discount}% off.': 'Nabídka dne — sleva {discount} %.',
      'Item will be equipped immediately after purchase.':
          'Kus se po koupi rovnou nasadí.',
      'Balance after purchase': 'Zůstatek po nákupu',
      'Bundle {name}': 'Komplet {name}',
      'Collection activates and adds its set bonus.':
          'Kolekce se aktivuje a přidá svůj bonus.',
      'OWNED': 'VLASTNĚNO',
      'PRESTIGE {prestige}': 'PRESTIŽ {prestige}',
      'SPONSORED': 'SPONZORSKÉ',
      'UNLOCK IN PRO': 'ODEMKNOUT V PRO',
      'UNLOCK IN PLUS': 'ODEMKNOUT V PLUS',
      'Data not available.': 'Data nejsou dostupná.',
      'Send support email to {email}': 'Odeslat e-mail podpoře na {email}',
      'Fan': 'Fanoušek',
      'Live Beacon is unavailable in offline mode.':
          'Live Beacon není dostupný v offline režimu.',
      'Track my live workout ({athlete}) on RunCyra Live Beacon: {url}':
          'Sleduj můj živý trénink ({athlete}) na RunCyra Live Beacon: {url}',
      'Server connection is offline. Stay disciplined and focus on safe completion of your planned session once connected again.':
          'Připojení k serveru je offline. Drž se disciplíny a po připojení bezpečně dokonči plánovaný trénink.',
      'Give me a tough challenge!': 'Dej mi těžkou výzvu!',
      'How do I push through fatigue?': 'Jak překonám únavu?',
      'Why run block starts?': 'Proč běžet block starts?',
      'Server connection is offline. Take a deep breath, prioritize recovery, and check your connection before asking again.':
          'Připojení k serveru je offline. Zhluboka dýchej, dej přednost regeneraci a po obnovení spojení zkus dotaz znovu.',
      'How should I breathe today?': 'Jak dnes správně dýchat?',
      'How to calm my mind before a race?': 'Jak zklidnit mysl před závodem?',
      'What to do for calf tightness?': 'Co dělat při bolesti lýtka?',
      'Offline right now, but keep showing up! Check your connection and try sending your message again soon.':
          'Momentálně jsi offline, ale nepolevuj! Zkontroluj připojení a pošli zprávu znovu za chvíli.',
      'I need encouragement!': 'Potřebuji povzbudit!',
      'How to celebrate today\'s workout?': 'Jak oslavit dnešní trénink?',
      'Hydration recommendations': 'Doporučení pro hydrataci',
      'Sorry, the server is currently unavailable. Please check your internet connection and try sending your question again.':
          'Omlouvám se, server je momentálně nedostupný. Zkontrolujte prosím připojení k internetu a zkuste dotaz odeslat znovu.',
      'What is my ACWR ratio?': 'Jaký je můj poměr ACWR?',
      'Explain Zone 2 training': 'Vysvětli trénink v zóně 2',
      'Offline Mode (On-device)': 'Režim Offline (Plně na zařízení)',
      'Online Mode (Cloud Sync)': 'Režim Online (Cloudová synchronizace)',
      'The app works 100% offline. Disciplines, local biometrics, and workouts are saved directly on your device.':
          'Aplikace a 3D stadion fungují 100% nezávisle na internetu. Všech 26 disciplín, lokální biometrie, fotofiniš, radar i tréninky se ukládají přímo do paměti telefonu.',
      'The app syncs your workouts and backups with cloud services.':
          'Aplikace synchronizuje data a zálohy tréninků s cloudovými službami.',
      'Anti-Cheat: Unrealistic maximum running speed ({speed} km/h). Workout was rejected.':
          'Anti-Cheat: Detekována nereálná maximální rychlost běhu ({speed} km/h). Záznam byl zamítnut.',
      'Anti-Cheat: Average speed ({speed} km/h) exceeds human biological limits for continuous running.':
          'Anti-Cheat: Průměrná rychlost ({speed} km/h) překračuje biologické limity člověka pro souvislý běh.',
      'Anti-Cheat: Mismatch detected between high pace ({speed} km/h) and low heart rate ({hr} bpm). Possible assisted movement.':
          'Anti-Cheat: Zjištěn nesoulad mezi vysokým tempem ({speed} km/h) a nízkou tepovou frekvencí ({hr} bpm). Podezření na asistovaný pohon.',
      'Offline mode: Workout was signed locally and queued for sync.':
          'Režim offline: Trénink byl lokálně podepsán a zařazen do fronty na synchronizaci.',
      'Workout verified by anti-cheat and saved.':
          'Trénink byl úspěšně ověřen anti-cheatem a uložen.',
      'AWS ingestion server is temporarily unavailable. Workout was saved safely locally.':
          'AWS Ingestion server je dočasně nedostupný. Trénink byl bezpečně uložen lokálně.',
      'Invalid response format from server':
          'Neplatný formát odpovědi od serveru',
      'Could not retrieve a response.': 'Nepodařilo se získat odpověď.',
      'Running Training & Zone 2 (Offline Cache)':
          'Běžecká příprava a zóna 2 (Offline Cache)',
      'What are my weak spots?': 'Jaké jsou moje slabé stránky?',
      'Signed in with Google. Data restored from cloud.':
          'Přihlášeno přes Google. Data obnovena z cloudu.',
      'Google account connected successfully.':
          'Účet Google byl úspěšně připojen.',
      'Signed in with Apple. Data restored from cloud.':
          'Přihlášeno přes Apple. Data obnovena z cloudu.',
      'Apple account connected successfully.':
          'Účet Apple byl úspěšně připojen.',
      'Apple sign-in failed: {error}':
          'Přihlášení přes Apple se nezdařilo: {error}',
      'Sign out of account?': 'Odhlásit se z účtu?',
      'Your data remains safely stored in the cloud and on your device. Cloud sync will pause until you sign in again.':
          'Data zůstanou bezpečně uložena v cloudu i na zařízení. Cloudová synchronizace bude pozastavena do příštího přihlášení.',
      'You have been signed out.': 'Byli jste úspěšně odhlášeni.',
      'Cloud sync completed successfully.':
          'Cloudová synchronizace proběhla úspěšně.',
      'Backup skipped: {reason}': 'Záloha byla přeskočena: {reason}',
      'no changes': 'žádné změny',
      'Restore data from cloud?': 'Obnovit data z cloudu?',
      'Downloads your saved workouts, personal records, and settings from cloud backup.':
          'Stáhne vaše uložené aktivity, osobní rekordy a nastavení z cloudové zálohy.',
      'Download and restore data': 'Stáhnout a obnovit data',
      'Data successfully restored from cloud.':
          'Data byla úspěšně obnovena z cloudu.',
      'Backup restore failed: {error}':
          'Obnova ze zálohy se nezdařila: {error}',
      'Backup restore failed.': 'Obnova ze zálohy se nezdařila.',
      'Cloud backup found, local data is up to date.':
          'Cloudová záloha nalezena, lokální data jsou aktuální.',
      'No cloud backup found.': 'V cloudu nebyla nalezena žádná záloha.',
      'Permanently delete account?': 'Trvale smazat účet?',
      'This action is irreversible under Apple Guideline 5.1.1 and GDPR. All cloud data, workouts, personal records, and local storage will be permanently deleted.':
          'Tato akce je nevratná podle směrnic Apple (Guideline 5.1.1) a GDPR. Všechna vaše data v cloudu, tréninky, osobní rekordy i místní databáze budou trvale a kompletně odstraněny.',
      'DELETE PERMANENTLY': 'TRVALE SMAZAT',
      'Failed to delete cloud data. Local data was preserved — check your connection and try again.':
          'Smazání cloudových dat selhalo. Lokální data nebyla odstraněna — zkontrolujte připojení a zkuste to znovu.',
      'Your account and all associated data were permanently deleted.':
          'Váš účet i veškerá související data byla trvale smazána.',
      'Account deletion error: {error}': 'Chyba při mazání účtu: {error}',
      'Not available': 'Není k dispozici',
      'Cloud backup diagnostics': 'Diagnostika cloudové zálohy',
      'Local storage': 'Lokální úložiště',
      'Loading...': 'Načítání...',
      '{keys} keys ({total} entries)': '{keys} klíčů ({total} záznamů)',
      'Last cloud backup': 'Poslední cloudová záloha',
      'Verifying...': 'Ověřování...',
      'Not signed in': 'Nepřihlášen',
      'Backup not found': 'Záloha nenalezena',
      'Last data restore': 'Poslední obnova dat',
      'Pending outgoing changes': 'Čekající změny k odeslání',
      'Changes pending': 'Čeká na odeslání',
      'Up to date': 'Aktuální',
      'Last sync error': 'Poslední chyba synchronizace',
      'No errors': 'Žádná',
      'PROFILE & CLOUD ACCOUNT': 'PROFIL & CLOUDOVÝ ÚČET',
      'Workout data, personal records, and biometrics are encrypted in the cloud.':
          'Data tréninků, osobních rekordů a biometrie jsou bezpečně šifrována v cloudu.',
      'Google account': 'Google účet',
      'Backup error': 'Chyba zálohy',
      'Sync pending': 'Čeká na sync',
      'Backup active': 'Záloha aktivní',
      'Sync now': 'Synchronizovat nyní',
      'Upload latest workouts to cloud':
          'Odeslat nejnovější tréninky do cloudu',
      'Restore from backup': 'Obnovit data ze zálohy',
      'Download workouts and PRs from cloud':
          'Stáhnout tréninky a osobní rekordy z cloudu',
      'Cloud backup details': 'Podrobnosti cloudové zálohy',
      'View': 'Zobrazit',
      'Delete account and personal data': 'Smazat účet a osobní data',
      'Irreversible deletion of account and all data under Apple & GDPR rules':
          'Nevratné odstranění účtu a všech dat dle pravidel Apple a GDPR',
      'CLOUD BACKUP & SYNC': 'CLOUD ZÁLOHA A SYNCHRONIZACE',
      'Sign in for automatic encrypted backup of workouts, biometrics, and cross-device sync.':
          'Přihlášením získáte automatické šifrované zálohování tréninků, biometrie a synchronizaci mezi zařízeními.',
      'Back up your athlete profile': 'Zálohujte svůj atletický profil',
      'Sign in with Google or Apple to keep your training data, personal records, and biomechanics safe.':
          'Přihlaste se přes Google nebo Apple pro bezpečné uchování tréninkových dat, osobních rekordů a biomechanických analýz.',
      'By signing in, you agree to ': 'Přihlášením souhlasíte s ',
      'Continue with Apple': 'Pokračovat s Apple',
      'Continue with Google': 'Pokračovat přes Google',
      'Full effort': 'Plný výkon',
      'Maintenance': 'Udržovací',
      'Today\'s load & intensity': 'Dnešní zátěž & intenzita',
      'Today\'s target workout distance': 'Cílová vzdálenost dnešního tréninku',
      'Could not complete Strava connection. Please check your internet connection and try authorizing again.':
          'Propojení se Stravou se nepodařilo dokončit. Zkontrolujte prosím připojení k internetu a zkuste autorizaci znovu.',
      'Help Center & Support': 'Centrum nápovědy a podpora',
      'No synced weekly telemetry available yet. Connect to sync your recent runs.':
          'Zatím nemáš synchronizovanou týdenní telemetrii. Připoj se a synchronizuj své běhy.',
      'Failed to publish Live Beacon to server. Link was not shared.':
          'Live Beacon se nepodařilo publikovat na server. Odkaz nebyl sdílen.',
      'Add running shoes in your profile to plan shoe-matched routes.':
          'Přidej si v profilu běžecké boty, aby šlo plánovat trasy podle opotřebení obuvi.',
      'Illustrative preview loop — open Road Route Planner for turn-by-turn navigation & GPX export.':
          'Ilustrativní náhled okruhu — pro reálnou navigaci po cestách a export GPX otevři Plánovač tras.',
      'Open Road Route Planner': 'Otevřít Plánovač tras po cestách',
      'Copy summary': 'Kopírovat souhrn',
      'Offline': 'Offline',
      'Online': 'Online',
      'REMOVE ADS WITH PLUS': 'ODSTRANIT REKLAMY S PLUS ⚡',
      'Failed to calculate route. Please try again.':
          'Nepodařilo se vypočítat trasu. Zkuste to prosím znovu.',
      'Could not load territory overview.':
          'Nepodařilo se načíst přehled teritorií.',
      'Could not save auto-pause preference.':
          'Nepodařilo se uložit nastavení automatické pauzy.',
      'Could not load live segments.': 'Nepodařilo se načíst živé segmenty.',
      'Session saved locally, but route sync failed.':
          'Trénink byl uložen lokálně, ale synchronizace trasy selhala.',
      'PLUS MEMBERSHIP ACTIVE': 'ČLENSTVÍ PLUS AKTIVNÍ',
      'RUNCYRA PLUS': 'RUNCYRA PLUS',
      'Ad-free experience & 2x XP boost active':
          'Prostředí bez reklam a 2× XP boost aktivní',
      'Upgrade to PRO or ELITE for boutique discounts and recurring rewards.':
          'Přejděte na PRO nebo ELITE pro slevy v butiku a pravidelné odměny.',
      'Limited offer -80%': 'Časově omezená nabídka -80 %',
      'Unlock in Store': 'Odemknout v obchodě',
      'Help Center': 'Centrum nápovědy',
      'Support and bug report': 'Podpora a nahlášení chyby',
      'Need help or hit an issue? We attach a non-personal diagnostics summary (reports: {count}, backup status: {error}).':
          'Potřebujete poradit nebo jste narazili na problém? Připojíme souhrn diagnostiky bez osobních údajů (hlášení: {count}, stav zálohy: {error}).',
      'Need help or hit an issue? We attach a non-personal diagnostics summary (reports: {count}).':
          'Potřebujete poradit nebo jste narazili na problém? Připojíme souhrn diagnostiky bez osobních údajů (hlášení: {count}).',
      'Report a bug': 'Nahlásit chybu',
      'Frequently Asked Questions (FAQ)': 'Časté dotazy (FAQ)',
      'RunCyra — Bug report': 'RunCyra — Nahlášení chyby',
      'RunCyra — Support inquiry': 'RunCyra — Dotaz na podporu',
      'Please describe what happened:': 'Popište prosím, co se stalo:',
      '--- Diagnostics (non-personal data) ---':
          '--- Diagnostika (bez osobních údajů) ---',
      'Recorded session errors: {count}': 'Zaznamenané chyby v relaci: {count}',
      'Pending backup changes: {pending}': 'Čekající změny zálohy: {pending}',
      'Syncing with Strava or Garmin': 'Synchronizace se Stravou nebo Garminem',
      'Open Connected Services in Settings and select Strava or Garmin. If your token expired, tap Disconnect and re-authorize access. New workouts are downloaded automatically when you return to the app.':
          'V Nastavení otevřete sekci Připojené služby a vyberte Strava nebo Garmin. Pokud token vypršel, klepněte na Odpojit a znovu povolte přístup. Nové tréninky se stahují automaticky po návratu do aplikace.',
      'Cloud backup and data restore': 'Cloudová záloha a obnova dat',
      'Your workouts and settings are encrypted and backed up to AWS when signed in with Google or Apple. When offline, changes wait in a queue and upload once connection returns.':
          'Vaše tréninky a nastavení se šifrovaně zálohují do AWS při přihlášení účtem Google nebo Apple. Pokud jste v offline režimu, změny čekají ve frontě a nahrají se po obnovení připojení.',
      'Live Beacon and location sharing': 'Live Beacon a sdílení polohy',
      'A Live Beacon link can only be shared after the session upload is confirmed by the server. Privacy home zones automatically mask start and finish coordinates before sending.':
          'Odkaz na Live Beacon lze sdílet až po potvrzeném nahrání relace na server. Domovské zóny soukromí automaticky maskují startovní a cílové souřadnice před odesláním.',
      'RunCyra Pro subscription and restore purchases':
          'Předplatné RunCyra Pro a obnovení nákupu',
      'Manage your subscription directly in the App Store or Google Play. If Pro benefits do not appear on a new device, use the Restore Purchases button on the subscription screen.':
          'Předplatné spravujete přímo v App Store nebo Google Play. Pokud se výhody Pro nezobrazí na novém zařízení, použijte tlačítko Obnovit nákupy na obrazovce předplatného.',
      'Account deletion and personal data export (GDPR)':
          'Smazání účtu a export osobních údajů (GDPR)',
      'In Settings -> Privacy & Data (GDPR) you can export all your data to JSON or permanently delete your cloud profile and local records after biometric verification.':
          'V Nastavení -> Soukromí a data (GDPR) můžete exportovat všechna svá data do JSON nebo po biometrickém ověření trvale odstranit cloudový profil i lokální záznamy.',
      'need {coins} more': 'chybí {coins}',
      'DAILY\nDEAL': 'NABÍDKA\nDNE',
      'ALREADY OWNED': 'UŽ VLASTNÍŠ',
      'not enough coins yet': 'zatím nemáš dost',
      'GEAR POWER': 'SÍLA VÝBAVY',
      'PRESTIGE': 'PRESTIŽ',
      'COINS': 'MINCE',
      'unlocks gear': 'odemyká výbavu',
      'balance': 'zůstatek',
      'RECOMMENDED FOR': 'DOPORUČUJEME PRO',
      'Athlete Focus': 'Zaměření atleta',
      'WATCHLIST': 'SLEDUJEŠ',
      'How much you need to purchase': 'Kolik ti chybí do nákupu',
      'COLLECTION BUNDLES': 'KOMPLETY KOLEKCÍ',
      'Complete the set with a {discount}% discount':
          'Dokup zbytek setu se slevou {discount} %',
      'UPGRADES WITHIN REACH': 'VYLEPŠENÍ NA DOSAH',
      'Stronger than what you currently have equipped':
          'Silnější než to, co máš právě nasazené',
      'FRESHLY UNLOCKED': 'ČERSTVĚ ODEMČENO',
      'Unlocked by your prestige — you do not own them yet':
          'Odemkla je tvoje prestiž — ještě je nemáš',
      'UNLOCKING SOON': 'ZA CHVÍLI ODEMČENO',
      'Next item requires prestige {required} — {missing} more needed':
          'Nejbližší kus čeká na prestiž {required} — chybí ti {missing}',
      'ARSENAL JEWELS': 'KLENOTY ARZENÁLU',
      'The rarest gear the shop offers': 'To nejvzácnější, co obchod nabízí',
      'Missing {count} · save {savings}': 'Chybí {count} · ušetříš {savings}',
      'READY TO BUY': 'MŮŽEŠ KOUPIT',
      'HOLO-BOUTIQUE': 'HOLO-BUTIK',
      'ALL': 'VŠECHNO',
      'SPIKES': 'TRETRY',
      'SPEEDSUITS': 'KOMBINÉZY',
      'BIOMETRICS': 'BIOMETRIKA',
      'RECOVERY': 'REGENERACE',
      'PROTOTYPE': 'PROTOTYP',
      'ARSENAL SPECIFICATIONS': 'SPECIFIKACE ARZENÁLU',
      'SPEED': 'RYCHLOST',
      'WEIGHT': 'HMOTNOST',
      'DRAG': 'ODPOR',
      'DURABILITY': 'STAV',
      'EQUIPPED (TAP TO UNEQUIP)': 'VYBAVENO (KLEPNUTÍM ODEBRAT)',
      'EQUIP FOR RACE': 'NASADIT DO ZÁVODU',
      'EQUIPPED': 'VYBAVENO',
      'EQUIP': 'NASADIT',
      'Speed: {speed}': 'Rychlost: {speed}',
      'Equipped: {name}!': 'Nasazeno: {name}!',
      'Item purchased and equipped: {name}!':
          'Položka zakoupena a nasazena: {name}!',
      'Not enough EC credits! You need {count} more EC.':
          'Nedostatek EC kreditů! Chybí ti {count} EC.',
      'Not enough diamonds! You need {count} more 💎.':
          'Nedostatek diamantů! Chybí ti {count} 💎.',
      'Balance: {credits} EC credits': 'Zůstatek: {credits} EC kreditů',
      'Balance: {gems} diamonds': 'Zůstatek: {gems} diamantů',
      'HEALTHY': 'ZDRAVÝ',
      'Speed': 'Rychlost',
      'Endurance': 'Vytrvalost',
      'Strength': 'Síla',
      'Technique': 'Technika',
      'Mental': 'Mentální',
      'Energy': 'Energie',
      'Morale': 'Morálka',
      'RACE': 'ZÁVOD',
      'TRAIN': 'TRÉNOVAT',
      'SHOP': 'OBCHOD',
      'STATS': 'STATISTIKY',
      'Calendar': 'Kalendář',
      'Sponsor': 'Sponzor',
      'Achievements': 'Úspěchy',
      'Full Stats': 'Kompletní statistiky',
      'Daily Challenges': 'Denní výzvy',
      'Lightning Reflex': 'Bleskový reflex',
      'Full Send': 'Na plný plyn',
      'Clean Start': 'Čistý start',
      '+{xp} XP': '+{xp} XP',
      '⚡ PERSONAL BEST': '⚡ OSOBNÍ REKORD',
      '🌍 WORLD RECORD': '🌍 SVĚTOVÝ REKORD',
      '1st': '1.',
      '2nd': '2.',
      '3rd': '3.',
      '{n}th': '{n}.',
      'RT {time}s': 'RČ {time} s',
      '+{points} pts': '+{points} b.',
      'Gym': 'Posilovna',
      'Biomechanics Lab': 'Biomechanická laboratoř',
      'Coach Office': 'Kancelář trenéra',
      'Nutrition Center': 'Nutriční centrum',
      'Travel Office': 'Cestovní kancelář',
      'Media Center': 'Mediální centrum',
      'Sprint Intervals': 'Sprintové intervaly',
      'Tempo Run': 'Tempový běh',
      'Weights & Gym': 'Silový trénink & posilovna',
      'Technique Drills': 'Technická cvičení',
      'Recovery Session': 'Regenerační trénink',
      'Speed +60%': 'Rychlost +60 %',
      'Endurance +70%': 'Vytrvalost +70 %',
      'Strength +70%': 'Síla +70 %',
      'Technique +70%': 'Technika +70 %',
      'All stats +5%': 'Všechny statistiky +5 %',
      '{n} energy': '{n} energie',
      '{n} coins': '{n} mincí',
      'Prestige Level': 'Úroveň prestiže',
      'National Rank': 'Národní pořadí',
      'Fan Count': 'Počet fanoušků',
      'Season': 'Sezóna',
      'NOTIFICATION CENTER': 'CENTRÁLA OZNÁMENÍ',
      'Invitation: Zurich Diamond League': 'Pozvánka: Diamantová liga Curych',
      '2 hours ago': 'Před 2 hodinami',
      'You have been seeded in lane 4 of the Men\'s 100m Final.':
          'Byl jsi nasazen do dráhy č. 4 ve finále na 100 m mužů.',
      'WADA Pass: Negative Test': 'WADA Pass: Negativní test',
      'Yesterday': 'Včera',
      'Out-of-competition test clear. Hematocrit stable at 44.2%.':
          'Mimosoutěžní kontrola v plném pořádku. Hematokrit stabilní na 44.2 %.',
      'Sponsorship Bonus Credited': 'Sponzorská prémie připsána',
      '2 days ago': 'Před 2 dny',
      '+15,000 EC for achieving marketing milestone.':
          '+15 000 EC za splnění marketingového milníku.',
      'SPECIALIST STAFF ROSTER': 'REALIZAČNÍ TÝM SPECIALISTŮ',
      '+24% SYNERGY': '+24% SYNERGIE',
      'Head Sprint Coach': 'Hlavní trenérka sprintu',
      '+8% Explosive block start': '+8% Výbušná síla z bloků',
      'Physiotherapist & Recovery': 'Fyzioterapeut & regenerace',
      '-15% Hamstring injury risk': '-15% Riziko zranění hamstringů',
      'Sports Nutritionist': 'Sportovní nutriční specialistka',
      '+12% Glycogen replenishment rate': '+12% Rychlost obnovy glykogenu',
      'Biomechanics & AI Data Analyst': 'Biomechanický a AI datový analytik',
      '+4% Flight phase efficiency': '+4% Efektivita letové fáze kroku',
      'WADA BIOLOGICAL PASSPORT (ABP)': 'BIOLOGICKÝ PAS WADA (ABP)',
      'Athlete enrolled in RTP testing registry. All biological parameters demonstrate stable physiological profile without anomalies.':
          'Sportovec je zařazen v mezinárodním testovacím registru RTP. Všechny biologické parametry vykazují stabilní fyziologický profil bez anomálií.',
      'HEMATOCRIT': 'HEMATOKRIT',
      'Normal: 39-50%': 'Norma: 39-50 %',
      'RETICULOCYTES': 'RETICULOCYTY',
      'Normal: 0.5-1.5%': 'Norma: 0.5-1.5 %',
      'OFF-SCORE': 'OFF-SCORE',
      'Normal: < 103': 'Norma: < 103',
      'Clean record generates +25% sponsorship reputation bonus on all winnings.':
          'Čistý štít generuje +25% sponzorský reputační bonus k veškerým výhrám.',
      'World Rank #1 • Olympic Champion':
          'Světový žebříček #1 • Olympijský šampion',
      'GENETIC & PHYSIOLOGICAL PROFILE': 'GENETICKÝ & FYZIOLOGICKÝ PROFIL',
      'Genotype ACTN3': 'Genotyp ACTN3',
      'RR (Fast-twitch homozygote)': 'RR (Homozygot rychlých svalových vláken)',
      'Fast-twitch ratio': 'Poměr rychlých vláken',
      '78.4% Type IIx / IIa': '78.4 % Typ IIx / IIa',
      'VO2max capacity': 'VO2max kapacita',
      '68.2 ml/kg/min': '68.2 ml/kg/min',
      'Max stride frequency': 'Maximální frekvence kroků',
      '4.88 Hz': '4.88 Hz',
      'CAREER HQ': 'CENTRÁLA KARIÉRY',
      'DNA: ACTN3 RR Fast-twitch fibers': 'DNA: ACTN3 RR Rychlá svalová vlákna',
      'NEXT MEET: ZURICH DIAMOND LEAGUE':
          'DALŠÍ MÍTINK: DIAMANTOVÁ LIGA CURYCH',
      'Weltklasse Zurich • Men\'s 100m Final':
          'Weltklasse Curych • Finále 100 m mužů',
      'ENTER': 'VSTOUPIT',
      'SUPPORT TEAM': 'REALIZAČNÍ TÝM',
      '4/4 Specialists': '4/4 Specialistů',
      '+24% Team synergy': '+24% Synergie týmu',
      'WADA PASSPORT': 'PASSPORT WADA',
      '100% Clean': '100% Čistý',
      '+25% Sponsor bonus': '+25% Bonus sponzora',
      'QUICK MODULE ACCESS': 'RYCHLÝ PŘÍSTUP K MODULŮM',
      'Shoe Lab': 'Laboratoř treter',
      'Holo Boutique': 'Holo butik',
      'Decathlon Center': 'Desetibojařské centrum',
      'Wealth Vault': 'Trezor jmění',
      'DIAMOND': 'DIAMANTOVÁ',
      'WORLD': 'SVĚTOVÁ',
      'CONTINENTAL': 'KONTINENTÁLNÍ',
      'NATIONAL': 'NÁRODNÍ',
      'REGIONAL': 'REGIONÁLNÍ',
      'LOCAL': 'MÍSTNÍ',
      'SEMI-FINAL': 'SEMIFINÁLE',
      'FINAL': 'FINÁLE',
      'Weather: Clear': 'Jasno',
      'Weather: Rainy': 'Déšť',
      'Weather: Cold': 'Chladno',
      'Weather: Hot & Humid': 'Horko a vlhko',
      'Weather: Night Session': 'Večerní mítink',
      'Weather: Overcast': 'Zataženo',
      'Weather: Windy': 'Větrno',
      'Load': 'Zátěž',
      'RACE READY': 'PŘIPRAVEN K ZÁVODU',
      'BELOW PEAK': 'POD OPTIMEM',
      'LOW ENERGY': 'NÍZKÁ ENERGIE',
      'INJURED — RACE RISK': 'ZRANĚNÍ — RIZIKO ZÁVODU',
      'Injury: Minor': 'Lehké',
      'Injury: Moderate': 'Střední',
      'Injury: Major': 'Vážné',
      'Injury: Career-Threatening': 'Kariéru ohrožující',
      'Inside/Outside — blind on bends':
          'Vnitřní/Vnější — horší přehled v zatáčce',
      'Prime draw — centre': 'Optimální los — střed',
      'Mid-pack view': 'Pohled ze středu pole',
      '3D STADIUM & LANE TACTICS (LANE {lane})':
          '3D STADION & TAKTIKA DRÁHY (DRÁHA {lane})',
      '3D RELAY EXCHANGE KINEMATICS': '3D KINEMATIKA PŘEDÁVKY ŠTAFETY',
      '3D HURDLE CLEARANCE KINEMATICS': '3D KINEMATIKA PŘEKÁŽKOVÉHO BĚHU',
      '3D OLYMPIC STADIUM & LANE TACTICS (LANE {lane})':
          '3D OLYMPIJSKÝ STADION & TAKTIKA DRÁHY {lane}',
      '3D RELAY EXCHANGE ZONE & SPRINT KINEMATICS':
          '3D PŘEDÁVKOVÉ ÚZEMÍ & ŠTAFETOVÁ KINEMATIKA',
      '3D HURDLE TRAJECTORY & FLIGHT KINEMATICS':
          '3D TRAJEKTORIE & KINEMATIKA PŘEKÁŽKY',
      'Energy below 50 — expect a significant performance penalty.':
          'Energie pod 50 — očekávej výrazný pokles výkonu.',
      'Energy below 50 — expect a mild performance penalty.':
          'Energie pod 50 — očekávej mírný pokles výkonu.',
      'Overtraining load detected — muscles are fatigued.':
          'Zjištěno přetrénování — svaly jsou unavené.',
      'Tailwind of +{wind} m/s — great for fast times, times may be wind-assisted.':
          'Vítr do zad +{wind} m/s — skvělé pro rychlé časy, mohou být s nedovolenou podporou.',
      'Headwind of {wind} m/s — expect slower times than usual.':
          'Protivítr {wind} m/s — očekávej pomalejší časy než obvykle.',
      'This is {round} — top 2 qualify. Give it everything!':
          'Toto je {round} — postupují první 2. Dej do toho všechno!',
      'Racing while injured carries re-injury risk. Consider resting.':
          'Závodění se zraněním nese riziko obnovení potíží. Zvaž odpočinek.',
      '100m Sprint': '100 m sprint',
      'Long Jump': 'Skok daleký',
      'Shot Put': 'Vrh koulí',
      'High Jump': 'Skok vysoký',
      '400m Dash': 'Běh na 400 m',
      '110m Hurdles': '110 m překážek',
      'Discus Throw': 'Hod diskem',
      'Pole Vault': 'Skok o tyči',
      'Javelin Throw': 'Hod oštěpem',
      '1500m Run': 'Běh na 1500 m',
      '100m Hurdles': '100 m překážek',
      '200m Dash': 'Běh na 200 m',
      '800m Run': 'Běh na 800 m',
      'Loaded historic profile: {title}': 'Načten historický profil: {title}',
      'Enter mark in ({unit}):': 'Zadej nový výkon v jednotkách ({unit}):',
      'e.g. 10.45 or 4:18.20': 'např. 10.45 nebo 4:18.20',
      'e.g. 7.85': 'např. 7.85',
      'Projected points:': 'Předpokládané body:',
      '{pts} pts': '{pts} b.',
      'Save Result': 'Uložit výsledek',
      'CHAMPIONSHIP DECATHLON': 'MISTROVSKÝ DESETIBOJ',
      'CHAMPIONSHIP HEPTATHLON': 'MISTROVSKÝ SEDMIBOJ',
      'Historic Presets': 'Historické předvolby',
      'Decathlon (Men · 10 events)': 'Desetiboj (Muži - 10 disp.)',
      'Heptathlon (Women · 7 events)': 'Sedmiboj (Ženy - 7 disp.)',
      'TOTAL SCORE (WORLD ATHLETICS)': 'CELKOVÉ SKÓRE (WORLD ATHLETICS)',
      'DAY 1': 'DEN 1',
      'DAY 2': 'DEN 2',
      '{pct}% of total': '{pct} % celku',
      'Target of {target} pts is already surpassed by current marks!':
          'Požadovaný počet bodů ({target} b.) je již překonán aktuálními výkony!',
      'Target of {target} pts is reached ahead of schedule!':
          'Cílová bodová meta ({target} b.) je s předstihem splněna!',
      'To surpass {target} pts, you need {mark} or faster in the final {event}.':
          'Pro pokoření hranice {target} bodů musíš v závěrečném běhu na {event} zaběhnout čas {mark} nebo rychlejší.',
      'TARGET POINT PROJECTION': 'PROJEKCE CÍLOVÉHO BODOVÉHO ZISKU',
      'COMBINED EVENTS BALANCE DIAGNOSTICS': 'DIAGNOSTIKA ROVNOVÁHY VÍCEBOJE',
      'Track & Hurdles': 'Běhy & Překážky',
      'Jumps': 'Skoky',
      'Throws': 'Vrhy & Hody',
      '3D JUMP KINEMATICS & BALLISTICS': '3D KINEMATIKA & BALISTIKA SKOKŮ',
      'Simulate center of mass, crossbar clearance, mat impact, and kinetic energy':
          'Simuluj křivku těžiště, laťku, polštář a kinetickou energii',
      'DAY 1: PERFORMANCES & POINTS': 'DEN 1: VÝKONY & BODY',
      'DAY 2: PERFORMANCES & POINTS': 'DEN 2: VÝKONY & BODY',
      'Subtotal: {pts} pts': 'Mezisoučet: {pts} b.',
      'Mark: {mark}': 'Záznam: {mark}',
      '3D Event Biomechanics': '3D Biomechanika disciplíny',
      '3D BALLISTIC TRAJECTORY: {event}': '3D BALISTICKÁ TRAJEKTORIE: {event}',
      'Historic Profiles & Combined Benchmarks':
          'Historické profily & etalony víceboje',
      '9,026 pts (First human in history over 9,000 pts)':
          '9 026 bodů (první člověk v historii nad 9000 b.)',
      '9,039 pts (Olympic record and sprint dominance)':
          '9 039 bodů (olympijský rekord a sprinterská dominance)',
      '7,013 pts (Peak women\'s heptathlon)':
          '7 013 bodů (vrcholný ženský sedmiboj)',
      'SHOE LAB & CARBON FORGE': 'LABORATOŘ TRETER & KARBONOVÁ VÝHEŇ',
      'Carbon plate rigidity: {pct}%': 'Tuhost karbonové desky: {pct}%',
      'ENERGY RETURN': 'NÁVRAT ENERGIE',
      'SPIKE PINS': 'HROTY',
      'CARBON PLATE RIGIDITY': 'TUHOST KARBONOVÉ DESKY',
      'SPIKE PIN CONFIGURATION': 'KONFIGURACE HROTŮ',
      '3D FOOT STRIKE & OUTSOLE BIOMECHANICS':
          '3D BIOMECHANIKA DOŠLAPU & PODRÁŽKY',
      'STRIKE MAP': 'MAPA DOŠLAPU',
      '3D EXPLODED MODEL': '3D EXPLODOVANÝ MODEL',
      'Prototype "{name}" has been forged for competition!':
          'Prototyp \'{name}\' byl vykován pro závody!',
      'FORGE CUSTOM SPIKES': 'VYKOVAT VLASTNÍ TRETRY',
      'Ceramic Pyramid (6mm Dry)': 'Keramická pyramida (6 mm sucho)',
      'Steel Needle (9mm Wet)': 'Ocelová jehla (9 mm mokro)',
      'Titanium OmniShark (7mm Spring)': 'Titanový OmniShark (7 mm pružnost)',
      'Cross Country (12mm Mud)': 'Krosový trn (12 mm bláto)',
      '{completed} / {total} MEETS COMPLETED':
          '{completed} / {total} MÍTINKŮ SPLNĚNO',
      'Rest Week': 'Volný týden',
      'ROUND': 'KOLO',
      'EVENT': 'DISCIPLÍNA',
      'WEEK': 'TÝDEN',
      'ATHLETE STATISTICS': 'STATISTIKY ATLETA',
      'Statistics reflect the living performance identity of your athlete. Every second and watt from real training counts here.':
          'Statistiky představují živou identitu výkonu tvého svěřence. Zde se sčítá každá sekunda a watt z reálného tréninku.',
      '#{rank} National': '#{rank} národní',
      '{count} Fans': '{count} fanoušků',
      'ABILITY PROFILE': 'PROFIL SCHOPNOSTÍ',
      'SKILL LEVELS & EXPERIENCE': 'ÚROVNĚ SCHOPNOSTÍ & ZKUŠENOSTI',
      'PERSONAL BESTS': 'OSOBNÍ REKORDY',
      'TIME / MARK': 'ČAS / VÝKON',
      'CAREER TOTALS': 'KARIÉRNÍ BILANCE',
      'Races': 'Závodů',
      'Wins': 'Výher',
      'Podiums': 'Pódií',
      'National': 'Národní',
      'World': 'Svět',
      'Fans': 'Fanoušci',
      '3D MUSCLE ATLAS & GYM BREAKDOWN': '3D SVALOVÝ ATLAS & GYM ROZBORKA',
      '3D muscle breakdown, real-time activation, MyGrowth academy & exercise biomechanics.':
          '3D rozpad svalů, zapojení v reálném čase, MyGrowth akademie & biomechanika cviků.',
      'OPEN': 'OTEVŘÍT',
      '3D START BLOCKS & REACTION TIME': '3D START BLOKY & REAKČNÍ ČAS',
      'Pedal angle setup, strain gauge force in blocks & reaction start.':
          'Nastavení úhlů pedálů, tenzometrické síly v blocích & reakční start.',
      'TEST': 'TEST',
      '3D OLYMPIC START BLOCKS & REACTION RIG':
          '3D OLYMPIJSKÉ START BLOKY & REAKČNÍ RIG',
      'INJURY!': 'ZRANĚNÍ!',
      'SESSION COMPLETE': 'TRÉNINK DOKONČEN',
      'Physio & Recovery': 'Fyzio & regenerace',
      'Race Simulation': 'Závodní simulace',
      'High-intensity 30m × 10 repeats on the track. Peak speed stimulus.':
          'Vysoce intenzivních 10 × 30 m na dráze. Maximální stimul rychlosti.',
      '30-minute aerobic run at 75% effort. Builds race endurance.':
          '30minutový aerobní běh na 75 % úsilí. Buduje závodní vytrvalost.',
      'Lower body compound lifts (squats, power cleans, deadlifts).':
          'Komplexní cviky na nohy (dřepy, přemístění, mrtvé tahy).',
      'A/B drills, wicket runs, block starts with coach feedback.':
          'A/B drily, běh přes překážky, starty z bloků se zpětnou vazbou trenéra.',
      'Deep tissue massage and cryotherapy. Restores morale and reduces injury risk.':
          'Hloubková masáž a kryoterapie. Obnovuje morálku a snižuje riziko zranění.',
      'Full race effort with video analysis. Balanced gains across all stats.':
          'Plné závodní nasazení s videoanalýzou. Vyvážený rozvoj všech schopností.',
      '+{energy} energy': '+{energy} energie',
      '-{energy} energy': '-{energy} energie',
      '+{risk}% risk': '+{risk} % riziko',
      '{risk}% risk': '{risk} % riziko',
      'AVAILABLE DEALS': 'DOSTUPNÉ NABÍDKY',
      'No Sponsor': 'Bez sponzora',
      '+{coins}🪙/week': '+{coins} 🪙/týden',
      'Common equipment only': 'Pouze běžné vybavení',
      'Rare equipment access': 'Přístup k vzácnému vybavení',
      'Epic + Championship equipment': 'Epické a mistrovské vybavení',
      'A local athletics equipment company. Good first deal to kickstart your profile.':
          'Místní výrobce atletického vybavení. Skvělá první smlouva pro nakopnutí profilu.',
      'A recognised national brand. Media coverage and better gear included.':
          'Uznávaná národní značka. Včetně mediální pozornosti a lepší výbavy.',
      'Elite global sponsorship. Championship gear, media tours, full backing.':
          'Elitní globální sponzoring. Mistrovská výbava, mediální turné a plné zázemí.',
      '{fans} fans': '{fans} fanoušků',
      'PROMOTED': 'POSTUP',
      'RELEGATED': 'SESTUP',
      'Moving up to {tier}': 'Postup do {tier}',
      'Dropping to {tier}': 'Sestup do {tier}',
      'Staying in {tier}': 'Setrvání v {tier}',
      'SEASON STATS': 'STATISTIKY SEZÓNY',
      'MEETS': 'MÍTINKY',
      'PODIUMS': 'PÓDIA',
      'FANS GAINED': 'ZÍSKANÍ FANOUŠCI',
      'PB SET': 'NOVÝ OR',
      'NEXT TIER': 'DALŠÍ ÚROVEŇ',
      'YES': 'ANO',
      'NO': 'NE',
      'SEASON BONUSES': 'SEZÓNNÍ ODMĚNY',
      'Coin Bonus': 'Odměna v mincích',
      'Promotion Bonus': 'Bonus za postup',
      '+50% XP applied': '+50 % XP uplatněno',
      'of {total}': 'z {total}',
      'PEAK SPEED': 'MAX. RYCHLOST',
      'LEGAL': 'REGULÉRNÍ',
      'ILLEGAL': 'NEREGULÉRNÍ',
      'NATIONAL RANK': 'NÁRODNÍ POŘADÍ',
      'WORLD RANK': 'SVĚTOVÉ POŘADÍ',
      'RANKING PTS': 'BODY V ŽEBŘÍČKU',
      'GAINS': 'ODMĚNY & ZISKY',
      'LEVEL UPS': 'NOVÉ ÚROVNĚ',
      'SLIT-SCAN 1000 FPS': 'SLIT-SCAN 1000 FPS',
      'HEAVY SOIL TRACK': 'TĚŽKÁ ŠKVÁRA',
      'LIGHT CLAY SCUFF': 'LEHKÁ ANTUKA',
      'Aero Drag Penalty': 'Aerodynamický odpor',
      'Fabric Wear Factor': 'Opotřebení dresu',
      'Spike Scuffs': 'Škrábance od treter',
      '{count} count': '{count} stop',
      'DIVISION RIVALS': 'RIVALOVÉ V DIVIZI',
      'Complete your first meet to unlock division rivals.':
          'Dokonči svůj první mítink k odemčení divizních rivalů.',
      'No division rivals yet. Complete a meet to spark personal rivalries.':
          'Zatím žádní rivalové v divizi. Jeden ostrý mítink stačí k zažehnutí osobního souboje.',
      '{name} is your closest rival in {event}. Track your head-to-head times and point gap.':
          '{name} je tvůj nejbližší sok v disciplíně {event}. Sleduj vzájemné časy a bodový odstup.',
      '{n} rival|{n} rivals': '{n} rival|{n} rivalové|{n} rivalů',
      '{n} win|{n} wins': '{n} výhra|{n} výhry|{n} výher',
      'WINS': 'VÝHRY',
      'Leading by {gap}': 'Vedeš o {gap}',
      'Trailing by {gap}': 'Ztrácíš o {gap}',
      'Rankings are calculated from personal bests against World Athletics standards. Wind-assisted marks are excluded.':
          'Žebříčky jsou kalkulovány z osobních rekordů vůči standardům World Athletics. Výkony s nedovolenou podporou větru se nezapočítávají.',
      '{wins} wins · #{rank} National': '{wins} výher · #{rank} národní',
      '-{gap}s lead': '-{gap}s náskok',
      '+{gap}s behind': '+{gap}s ztráta',
      'Rank #{pos} in division · #{rank} National':
          'Pozice #{pos} v divizi · #{rank} národní',
      'PERSONAL BEST (PB)': 'OSOBNÍ REKORD (PB)',
      'SEASON WINS': 'SEZÓNNÍ VÝHRY',
      'RIVALRY HEAT': 'ŽÁR RIVALITY',
      'Quads (Thighs)': 'Kvadricepsy (Stehna)',
      'Accumulated stress from hill sprints and interval reps.':
          'Nahromaděný stres z kopců a intervalových náběhů.',
      'Hamstrings': 'Hamstringy',
      'Tightness from high-velocity sprints and rapid deceleration.':
          'Zkrácení ze sprintů s vysokou rychlostní zátěží.',
      'Calf Muscles': 'Lýtkové svaly',
      'Stiffness from cadence drills and light tempo runs.':
          'Tuhost z tréninků kadence v lehkých tempovkách.',
      'Achilles Tendons': 'Achillovy šlachy',
      'Critical overload zone from transitioning to carbon-plated spikes.':
          'Kritická zóna přetížení při přechodu na karbonové obutí.',
      'INHALE': 'NADECHNOUT',
      'SLOW INHALE...': 'POMALÝ NÁDECH...',
      'PREPARE TO EXHALE': 'PŘIPRAVIT NA VÝDECH',
      'HOLD DURING EXHALE': 'ZADRŽET BĚHEM VÝDECHU',
      'EXHALE & RELEASE!': 'VÝDECH & UVOLNĚNÍ!',
      'MAINTAIN TENSION': 'UDRŽET NAPĚTÍ',
      'Treatment successful! {muscle} released. Injury risk reduced by 15%!':
          'Léčba úspěšná! {muscle} uvolněn. Riziko zranění kleslo o 15%!',
      'PHYSIO REHAB CENTER': 'FYZIO-REHABILITAČNÍ CENTRUM',
      'ATHLETE ANATOMICAL MAP': 'ANATOMICKÁ MAPA ATLETA',
      'Tap any muscle zone above to begin targeted massage therapy.':
          'Klikněte na jakoukoliv zónu výše k zahájení masáže.',
      'PHYSIO & MUSCLE RELEASE': 'FYZIO A UVOLNĚNÍ SVALŮ',
      'Acute muscle tension:': 'Akutní napětí svalu:',
      'MUSCLE FULLY REHABILITATED!': 'SVAL JE PLNĚ UVOLNĚN!',
      'Excellent recovery. You can select another tense muscle from the map.':
          'Výborně. Můžete vybrat jiný tenzní sval z mapy.',
      'Ready for Massage Therapy': 'Připraveno k masáži',
      'Synchronize your breath with targeted pressure strokes to flush accumulated lactic acid.':
          'Synchronizujte dech a dotyk k uvolnění nahromaděné laktátové kyseliny.',
      'START TREATMENT': 'ZAHÁJIT LÉČBU',
      'TAP IN RELEASE ZONE (EXHALE)': 'KLEPNĚTE V ZÓNĚ UVOLNĚNÍ (VÝDECH)',
      'P2P Wager Duels': 'P2P Sázkové Duely',
      'SOCIALFI 3.0 & P2P WAGER DUELS': 'SOCIALFI 3.0 & P2P WAGER ZÁVODY',
      'Challenge community rivals to GET token wager duels. To eliminate cheating, every completed race undergoes military-grade cryptographic anti-cheat telemetry verification.':
          'Vyzvi soupeře ze své komunity na sázkový duel o GET mince. Abychom zamezili podvodům, každý finální běh prochází armádním anti-cheat telemetrickým skenerem.',
      'ACTIVE DUELS': 'AKTIVNÍ DUELY',
      'COINS WON': 'VYHRANÉ MINCE',
      'ANTI-CHEAT SCORE': 'ANTI-CHEAT SCORE',
      'ACTIVE DUELS & WAGERS': 'AKTIVNÍ DUELY A SÁZKY',
      'Distance: {distance} | Metric: {metric}':
          'Vzdálenost: {distance} | Kritérium: {metric}',
      'CHALLENGE STATUS': 'STAV VÝZVY',
      'Awaiting your confirmation': 'Čeká na tvé potvrzení výsledku',
      'Opponent completed race': 'Soupeř dokončil běh',
      'Awaiting your race': 'Čeká na tvůj běh',
      'Unconfirmed': 'Nepotvrzeno',
      'VERIFY & EVALUATE': 'OVĚŘIT A VYHODNOTIT',
      'NOT RUN YET': 'ZATÍM NEBĚŽENO',
      'ANTI-CHEAT TELEMETRY AUDIT': 'ANTI-CHEAT TELEMETRICKÁ KONTROLA',
      'Verifying route, cadence, and GPS satellite consistency for the duel with {opponent}.':
          'Probíhá ověřování trasy, kadence a konzistence dat sítě GPS pro duel s běžcem {opponent}.',
      'DUEL VERIFIED SUCCESSFULLY': 'DUEL ÚSPĚŠNĚ OVĚŘEN',
      'Cryptographic telemetry for {opponent} and your performance has been 100% verified with zero anomalies.':
          'Kryptografická telemetrie běžce {opponent} i tvá vlastní byla stoprocentně zvalidována bez známek podvodů.',
      'Route distance:': 'Délka trasy:',
      'Your time (Verified):': 'Tvůj čas (Ověřený):',
      'WAGER PAYOUT:': 'VÝHRA SÁZKY:',
      'CLAIM PAYOUT & CLOSE': 'ZAVŘÍT A VYZVEDNOUT VÝHRU',
      'Time (Pace)': 'Čas (Tempo)',
      'Elevation Gain': 'Nastoupané metry',
      'Max Speed': 'Maximální rychlost',
      'DIAMOND LEAGUE CIRCUIT': 'OKRUH DIAMANTOVÉ LIGY',
      'DIAMOND TROPHY RACE': 'SOUBOJ O DIAMANTOVOU TROFEJ',
      'QUALIFIED FOR BRUSSELS FINAL ({pts} PTS)':
          'KVALIFIKOVÁN DO BRUSELSKÉHO FINÁLE ({pts} BODŮ)',
      '{pts} pts needed to qualify': 'Chybí ještě {pts} bodů ke kvalifikaci',
      'SEASON MEETS': 'MÍTINKY SEZÓNY',
      'UPCOMING': 'PŘIPRAVUJE SE',
      'Recovered Energy': 'Obnovená energie',
      '{current}/100 energy now': '{current}/100 energie nyní',
      'Sponsor Payout': 'Sponzorská platba',
      'Weekly contract earnings': 'Odměny z týdenních smluv',
      'Training Progress': 'Tréninkový postup',
      'Your athlete kept training': 'Tvůj svěřenec pokračoval v tréninku',
      'Injury Healed': 'Zranění vyléčeno',
      'Fully recovered and ready': 'Jsi plně zregenerován a připraven',
      'Injury Treatment': 'Léčba zranění',
      'Recovery continued while away':
          'Regenerace pokračovala během nepřítomnosti',
      'Fan Base': 'Fanouškovská základna',
      '{total} total fans': '{total} celkem fanoušků',
      'Weeks Advanced': 'Uplynulé týdny',
      'Currently in Week {week} of season': 'Nyní probíhá {week}. týden sezóny',
      'Less than an hour': 'Méně než hodinu',
      '{n} hour|{n} hours': '{n} hodina|{n} hodiny|{n} hodin',
      '{n} day|{n} days': '{n} den|{n} dny|{n} dní',
      'CONTINUE': 'POKRAČOVAT',
      'QUANTUM DUELS AGAINST YOUR BEST SELF':
          'KANT-TECH DUELY PROTI VLASTNÍMU JÁ',
      'Holographic shadow duel lets you race real-time against your Personal Best (PB) ghost or an AI-generated pacer.':
          'Holografický stínový souboj ti umožní závodit v reálném čase s duchem tvého osobního rekordu (PB) nebo s AI vygenerovaným tempařem.',
      'HOLOGRAPHIC DUEL COCKPIT': 'KABINA HOLOGRAFICKÉHO SOUBOJE',
      'READY': 'PŘIPRAVENO',
      'LIVE BATTLE': 'ŽIVÝ SOUBOJ',
      'GAP TO SHADOW': 'ROZDÍL OD STÍNU',
      'DUEL TIME: {time}': 'ČAS SOUBOJE: {time}',
      'DUEL SPEED CONTROL PANEL (SIMULATION)':
          'ŘÍDÍCÍ PANEL RYCHLOSTI SOUBOJE (SIMULACE)',
      'Adjust your running speed and cadence to test shadow reactions and cyber coach feedback.':
          'Upravujte svou rychlost a kadenci k otestování reakcí holografického stínu a klanového AI kouče.',
      'Your Running Speed': 'Tvoje rychlost běhu',
      'AI Shadow Speed (PB)': 'Rychlost AI stínu (PB)',
      'CYBERNETIC COACH - AUDIO TELEMETRY LOG':
          'KYBERNETICKÝ KOUČ - AUDIO FEEDBACK LOG',
      'END SHADOW DUEL': 'UKONČIT STÍNOVÝ DUEL',
      'ACTIVATE HOLOGRAM & START': 'AKTIVOVAT HOLOGRAM & START',
      '🤖 CYBER COACH: Run started! AI shadow holds strict 4:41/km pace.':
          '🤖 CYBERNETICKÝ KOUČ: Běh zahájen! AI stín drží přesné tempo 4:41/km.',
      '🤖 CYBER COACH: Personal best (PB) hologram activated!':
          '🤖 CYBERNETICKÝ KOUČ: Hologram tvého osobního rekordu (PB) aktivován!',
      '🤖 COACH: Trailing by {meters}m! Increase cadence to 182, drive with knees and align aerodynamically.':
          '🤖 KOUČ: Ztrácíš {meters} metrů! Zvedni kadenci na 182, zaber nohama a srovnej se do aerodynamického postoje.',
      '🤖 COACH: Excellent, shadow in sight! Surge by 0.5 km/h to break its lactate threshold.':
          '🤖 KOUČ: Skvěle, stín máš na dohled! Zrychli o 0.5 km/h a zlomíš jeho laktátovou zeď.',
      '🤖 COACH: Incredible! Leading by {meters}m. Hold the rhythm, your anaerobic zone is stable.':
          '🤖 KOUČ: Neuvěřitelné! Vedeš o {meters} metrů. Udržuj tempo, tvůj anaerobní limit je stabilní.',
      '🤖 COACH: Running stride for stride! Mental grit will decide the final kilometer.':
          '🤖 KOUČ: Běžíte bok po boku! Rozhodne tvá psychická odolnost v závěrečném kilometru.',
      'EKG Guild Boss Raid': 'EKG Cechovní Boss Raid',
      'CARDIO GUILD RAID ARENA': 'KARDIO CECHOVNÍ RAIDOIDNÍ ARÉNA',
      'Defeat cybernetic bosses with cooperative training. Zone 5 running (anaerobic threshold) triggers Critical Strikes. Monitor live ECG telemetry from guild runners.':
          'Porážej kybernetické bossy kooperativním tréninkem. Běh v zóně 5 (anaerobní práh) uděluje kritické zásahy (Critical Strike). Sleduj live EKG pulzy svých kumpánů.',
      'EXECUTE MANUAL RUNNER STRIKE': 'PROVÉST MANUÁLNÍ ZÁSAH BĚHEM',
      'GUILD LIVE TELEMETRY (ECG PULSES)': 'LIVE TELEMETRIE KLANU (EKG PULSY)',
      'WEEKEND GUILD RAID': 'VÍKENDOVÝ CECHOVNÍ RAID',
      'SMOG DRAGON (CYBERNETIC)': 'SMOGOVÝ DRAK (KYBERNETICKÝ)',
      'Remaining HP: {curr} / {max}': 'Zbývající HP: {curr} / {max}',
      'BOSS HEALTH POOL:': 'CELKOVÉ ZDRAVÍ BOSSE:',
      '{name} CRIT! -{dmg}': '{name} KRIT! -{dmg}',
      'BOSS RESET - REVIVED!': 'BOSS RESET - OŽIVENÍ!',
      'YOUR RUN STRIKE! -{dmg}': 'TVŮJ ÚDER BĚHEM! -{dmg}',
      'ZONE {zone}': 'ZÓNA {zone}',
      'Damage: {dmg} DMG': 'Úder: {dmg} DMG',
      'Me (Runner)': 'Já (Běžec)',
      '3D Guild Fortress': 'Guild Pevnost 3D',
      'CYBERNETIC HAVEN & GUILD COOPERATION':
          'KYBERNETICKÉ ÚTOČIŠTĚ A KOOPERACE CECHU',
      'Your guild fortress is powered by total team kilometers. Donate your Stamina points to upgrade defensive and financial structures.':
          'Vaše klanová pevnost je poháněna celkovými kilometry cechu. Darujte své zátěžové Stamina body k vylepšení obranných a finančních struktur klanu.',
      'GUILD BASE TACTICAL GRID': 'TAKTICKÝ PLÁN ZÁKLADNY CECHU',
      'CAMPUS LEVEL: V': 'ÚROVEŇ KAMPUSU: V',
      'Tap any structure on the grid to inspect and upgrade':
          'Kliknutím na budovu v plánu ji vyberete k upgradu',
      'MY STAMINA POINTS': 'MOJE STAMINA BODY',
      'GUILD KILOMETERS': 'CECHOVNÍ KILOMETRY',
      'COMMAND TERMINAL: {name}': 'ŘÍDÍCÍ TERMINÁL: {name}',
      'LEVEL': 'ÚROVEŇ',
      'Structure upgrade cost': 'Cena upgradu budovy',
      '{cost} Stamina points': '{cost} Stamina bodů',
      'UPGRADE': 'UPGRADOVAT',
      '🏰 Structure {name} upgraded to Level {level}!':
          '🏰 Budova {name} úspěšně upgradována na úroveň {level}!',
      '⚠️ Insufficient Stamina points to upgrade this structure!':
          '⚠️ Nedostatek Stamina bodů k upgradu této budovy!',
      'Cryo-Chamber (Recovery)': 'Kryo-léčebna (Regenerace)',
      'Accelerates muscle HRV recovery by 15% after heavy workouts.':
          'Zrychluje obnovu svalového HRV o 15% po těžkém tréninku.',
      'Cardio Pulse Generator': 'Kardio Pulsní Generátor',
      'Multiplies guild XP earned during aerobic running by 1.25x.':
          'Násobí cechovní body (XP) získané během aerobního běhu o 1.25x.',
      'Anti-Cheat Gate': 'Anti-Cheat Brána',
      'Encrypts duel telemetry logs with HMAC-SHA256 algorithms.':
          'Šifruje telemetrické logy klanových duelů HMAC-SHA256 algoritmem.',
      'GET Dividend Vault': 'GET Dividendová Banka',
      'Pays weekly dividends from conquered AR districts to all members.':
          'Vyplácí týdenní dividendy z dobytých AR parků všem členům.',
      'Escape from Abel Settlement': 'Útěk z Abelovy osady',
      'Sci-fi interval sprint. Escape from a pack of cybernetic wolves in a radioactive wasteland.':
          'Sci-fi intervalový sprint. Unikej před smečkou kybernetických vlků v radioaktivní pustině.',
      'Marsonaut 2026': 'Marsonaut 2026',
      'Rhythm run on Mars. Maintain a steady cadence to optimize exoskeleton oxygen reserves.':
          'Rytmický běh na Marsu. Udržuj stabilní kadenci pro optimalizaci kyslíkových zásob v exoskeletu.',
      'Lactate Shadow': 'Laktátový stín',
      'Endurance pursuit race. Run at the fatigue threshold and shake off the ghost of your own personal record.':
          'Vytrvalostní stíhací závod. Běž na prahu únavy a setřes stín svého vlastního rekordu.',
      'Hard': 'Těžká',
      'Medium': 'Střední',
      'Easy': 'Lehká',
      'Adventure completed! You earned +250 XP and +15 Morale!':
          'Dobrodružství dokončeno! Získáváte +250 XP a +15 Morálky!',
      'CRISIS! CYBER-WOLVES ARE CLOSING IN! Keep cadence above {targetBpm} and sprint!':
          'KRIZE! KYBER-VLCI SE BLÍŽÍ! Udržuj kadenci nad {targetBpm} a sprintuj!',
      'You were captured! Combo multiplier lost.':
          'Byl jsi polapen! Ztrácíš combo multiplikátor.',
      'Escape successful! Bonus +1500 points!':
          'Útěk úspěšný! Bonus +1500 bodů!',
      'MISS!': 'MINUTO!',
      'PERFECT!': 'PERFEKTNÍ!',
      'GREAT!': 'SKVĚLÉ!',
      'GOOD!': 'DOBRÉ!',
      'Score: {score}': 'Skóre: {score}',
      '{duration} min': '{duration} min',
      'Select Story': 'Vyberte Příběh',
      'Story broadcast active': 'Vysílání příběhu aktivní',
      'Player ready': 'Přehrávač připraven',
      'STOP RUN': 'ZASTAVIT BĚH',
      'START ADVENTURE': 'SPUSTIT ADVENTURU',
      'CYBER-WOLVES IN RANGE!': 'KYBER-VLCI NA DOSAH!',
      '{distance}m from you': '{distance}m od vás',
      'Your speed: {speed} m/s': 'Vaše rychlost: {speed} m/s',
      'SPRINT! Quick Tap': 'SPRINT! Rychlý Tap',
      'CADENCE EXERGAMING TRACK': 'KADENČNÍ EXERGAMING DRÁHA',
      'Start the adventure and tap to the rhythm of your strides!':
          'Spusťte adventuru a klepejte do rytmu kroků!',
      'Park Stromovka (Prague)': 'Park Stromovka (Praha)',
      'Quantum Cheetahs': 'Kvantoví Gepardi',
      'Medium (Zone 3)': 'Střední (Zóna 3)',
      'Letna Parks (Prague)': 'Letenské sady (Praha)',
      'Cybernetic Wolves': 'Kybernetičtí Vlci',
      'Hard (Zone 4)': 'Těžká (Zóna 4)',
      'Luzanky Park (Brno)': 'Park Lužánky (Brno)',
      'Solar Raptors': 'Solar Raptors',
      'Easy (Zone 2)': 'Lehká (Zóna 2)',
      'My Academy': 'Moje Akademie',
      '🛑 Strain workout was interrupted. Sector was not conquered.':
          '🛑 Zátěžový trénink byl přerušen. Sektor nebyl dobyt.',
      '🏁 Workout completed! Sector weakened. You can now claim control!':
          '🏁 Trénink dokončen! Sektor je oslaben. Nyní můžete převzít kontrolu!',
      'SECTOR CONQUERED!': 'SEKTOR DOBYT!',
      'Tactical assault in {name} completed successfully. The sector is now fully under your running academy control!':
          'Taktický útok v parku {name} byl úspěšně dokončen. Sektor je nyní plně pod kontrolou vaší běžecké akademie!',
      'GAME PRESTIGE': 'HERNÍ PRESTIŽ',
      'GET COINS': 'GET COINY',
      'GEOLOCATION GUILD DISTRICT CONQUEST':
          'GEOLOKAČNÍ CECHOVNÍ DOBÝVÁNÍ ÚZEMÍ',
      'Run in selected city parks to claim points for your guild. The guild with the highest weekly strain index claims control and receives dividends.':
          'Běhej ve vybraných městských parcích a přisuzuj body svému cechu. Cech s nejvyšším týdenním zátěžovým indexem přebírá kontrolu a rozděluje dividendy.',
      'CONTROLLED BY: {guild}': 'KONTROLUJE: {guild}',
      'Sector A: Entry': 'Sektor A: Vstup',
      'Sector B: Center': 'Sektor B: Střed',
      'Sector C: Runout': 'Sektor C: Výběh',
      'LIVE PHYSIOLOGICAL TELEMETRY': 'ŽIVÁ FYZIOLOGICKÁ TELEMETRIE',
      'RUN SIMULATION': 'SIMULACE BĚHU',
      'WORKOUT ENDED': 'TRÉNINK UKONČEN',
      'Distance Covered': 'Uběhnutá vzdálenost',
      'Workout Duration': 'Doba trvání tréninku',
      'Current Heart Rate': 'Aktuální tepová frekvence',
      'Mechanical Power': 'Mechanický výkon',
      'BIOCHEM FUSION (FLOWBIO + LINGO SYNC)':
          'BIOCHEMICKÁ FÚZE (FLOWBIO + LINGO SYNC)',
      'Estimated sodium sweat loss: {sweat} ml • Glycogen consumed: {glycogen} g':
          'Odhadovaný potní úbytek sodíku: {sweat} ml • Spálený glykogen: {glycogen} g',
      'Sector control share:': 'Podíl na kontrole sektoru:',
      'DIVIDEND POOL': 'DIVIDENDOVÝ BANK',
      'RUNNERS IN SECTOR': 'BĚŽCŮ V SEKTORU',
      'ROUTE DIFFICULTY': 'NÁROČNOST TRASY',
      'STOP RUN IN PARK': 'ZASTAVIT ZÁTĚŽOVÝ BĚH V PARKU',
      'START STRAIN RUN SIMULATOR': 'SPUSTIT ZÁTĚŽOVÝ SIMULÁTOR BĚHU',
      'CONSOLIDATE & CLAIM SECTOR': 'KONSOLIDOVAT A OBSADIT SEKTOR (CLAIM)',
      'SECTOR CONQUERED BY YOUR ACADEMY': 'SEKTOR DOBYT VAŠÍ AKADEMIÍ',
      '⚠️ ALARM: Solar Raptors launched a massive strain attack on Letna Park!':
          '⚠️ ALARM: Solar Raptors zahájili masivní zátěžový útok na Letenské sady!',
      '⚡ ANOMALY: Double GET reward detected in Stromovka Park for 2 hours!':
          '⚡ ANOMÁLIE: V parku Stromovka detekován dvojnásobný zisk GET na 2 hodiny!',
      '🛡️ DEFENSE: Quantum Shield of Quantum Cheetahs in Luzanky stabilized at 100%.':
          '🛡️ OBRANA: Kvantový štít Kvantových Gepardů v Lužánkách stabilizován na 100%.',
      '🤖 TELEMETRY: NeonStrider contributed 24.8 km to operation Mitochondrial Overload.':
          '🤖 TELEMETRIE: NeonStrider přispěl 24.8 km do operace Mitochondriální Přetížení.',
      '☠️ SYSTEM: Lactate breakdown detected in sector C of Letna battlefield.':
          '☠️ SYSTÉM: Detekován laktátový rozpad v sektoru C Letenského bojiště.',
      'STRAIN INJECTED! Your biometric data has been credited to the syndicate reactor.':
          '🚀 ZÁTĚŽ ÚSPĚŠNĚ VYSAZENA! Vaše biometrická data byla připsána do syndikátního reaktoru.',
      'Insufficient strain Stamina for airdrop! Run more in the field.':
          '⚠️ Nedostatek zátěžové Staminy pro airdrop! Běhejte více v terénu.',
      'Insufficient GET tokens to deploy this equipment!':
          '⚠️ Nedostatek GET tokenů k nasazení tohoto zařízení!',
      'EQUIPMENT DEPLOYED: {item} guards sector {park}.':
          '📡 ZAŘÍZENÍ NASAZENO: {item} hlídá sektor {park}.',
      '+10% Speed Point yield (Speed)': '+10% zisk Speed bodů (Rychlost)',
      '+12% climb points (Elevation)': '+12% body za stoupání (Převýšení)',
      '+15% HRV recovery rate (Recovery)':
          '+15% míra regenerace HRV (Regenerace)',
      'RUNNER FACTION ALLIANCE': 'FRAKČNÍ ALIANCE BĚŽCŮ',
      'CYBER-WOLVES': 'KYBER-VLCI',
      'QUANTUM CHEETAHS': 'KVANTOVÍ GEPARDI',
      'SOLAR RAPTORS': 'SOLAR RAPTOŘI',
      'ACTIVE GUILD SYNDICATE': 'AKTIVNÍ CECHOVNÍ SYNDIKÁT',
      'GUILD INFLUENCE TACTICAL MAP': 'TAKTICKÁ MAPA VLIVU CECHŮ',
      'Urban parks and geolocation nodes': 'Městské parky a geolokační uzly',
      'MY CONTROL: 48%': 'MOJE KONTROLA: 48%',
      'Cyber-Wolves (Prague)': 'Kyber-Vlci (Praha)',
      'Solar Raptors (Brno)': 'Solar Raptors (Brno)',
      'BIOMETRIC STRAIN TACTICAL INJECTION':
          'TAKTICKÁ INJEKCE BIOMETRICKÉ ZÁTĚŽE',
      'Convert Stamina to guild influence points':
          'Převeďte Staminu na vlivové body cechu',
      'READY FOR DATA AIRDROP': 'PŘIPRAVENO K VÝSADKU DAT',
      'UPLOADING BIOMETRICS...': 'NAHRÁVÁNÍ BIOMETRIKY...',
      'EXECUTE TACTICAL AIRDROP (45 STAMINA)':
          'PROVÉST TAKTICKÝ AIRDROP (45 STAMINA)',
      'CO-OP: SYNDICATE OPERATIONS': 'SPOLU HRA: SYNDIKÁTNÍ OPERACE',
      'ACTIVE CHALLENGES': 'AKTIVNÍ VÝZVY',
      'Operation "Mitochondrial Overload"':
          'Operace "Mitochondriální Přetížení"',
      'Run collective distance to charge clan antenna.':
          'Společně uběhnout vzdálenost k nabití klanové antény.',
      'Operation "Lactate Shield"': 'Operace "Laktátový Štít"',
      'Collective time in Zone 4+ to form defensive field.':
          'Společný čas v Zóně 4+ pro vytvoření obranného pole.',
      'Operation "Quantum Link"': 'Operace "Kvantové Spojení"',
      'Total step count to synchronize clan aura.':
          'Celkový počet kroků k synchronizaci klanové aury.',
      'STEPS': 'KROKŮ',
      'DEPLOYABLE ARSENAL & DEFENSE': 'ROZMÍSTITELNÝ ARZENÁL A OBRANA',
      'Secure control over park {park} by deploying guild structures with GET tokens.':
          'Zabezpečte kontrolu nad parkem {park} nasazením cechovních struktur za GET tokeny.',
      'Tachyon Beacon (1.5x Multiplier)': 'Tachyonový Maják (1.5x Multiplier)',
      'Quantum Shield Generator': 'Kvantový Generátor Štítu',
      'Neuro-Modulation Jammer': 'Neuro-Modulační Rušič',
      'Tachyon Beacon': 'Tachyonový Maják',
      'Multiplies syndicate points by 1.5x in park {park} for 24 hours.':
          'Násobí cechovní body o 1.5x v parku {park} po dobu 24 hodin.',
      'Stabilizes influence in park and blocks control decay for 12 hours.':
          'Stabilizuje vliv v parku a zablokuje rozpad kontroly na 12 hodin.',
      'Jams enemy sensors and masks our telemetry in sector.':
          'Zablokuje senzory soupeřů a zakryje naši telemetrii v sektoru.',
      'Talent tree saved · rating {rating}%':
          'Talentový strom uložen · rating {rating}%',
      'Unlock first: {blocked}': 'Nejdřív odemkni: {blocked}',
      'RANK {rank} · +{gain} {stat}': 'HODNOST {rank} · +{gain} {stat}',
      'Convergence C{tier}: {title}': 'Konvergence K{tier}: {title}',
      'Need {points} more for the full path.': 'Na celou cestu chybí {points}.',
      'Unlocked {nodes} for {points}.': 'Odemčeno {nodes} za {points}.',
      'Slots are full — remove something first.':
          'Sloty jsou plné — nejdřív něco sundej.',
      'This rank cannot be refunded now.': 'Tuhle hodnost teď vrátit nejde.',
      'Refunded {points} for {coins}.': 'Vráceno {points} za {coins}.',
      'Build "{name}" loaded.': 'Build „{name}“ načten.',
      'No free points — win a race and come back.':
          'Žádné volné body — vyhraj závod a vrať se.',
      'Nothing left to unlock in this branch.':
          'V této větvi už není co odemknout.',
      'Not enough coins': 'Nedostatek mincí',
      'Resetting talents costs {cost}. You only have {coins}.':
          'Reset talentů stojí {cost}. Máš jen {coins}.',
      'Reset talents?': 'Resetovat talenty?',
      'Refunds all invested points and restores attributes to base level. Costs {cost}.':
          'Vrátí všechny investované body a obnoví atributy na základní úroveň. Stojí {cost}.',
      'CONFIRM': 'POTVRDIT',
      'Talents reset · refunded {points}':
          'Talenty resetovány · vráceno {points}',
      'Academy Lvl {level} • {tier}': 'Akademie Lvl {level} • {tier}',
      'Back to constellation': 'Zpět na konstelaci',
      'BIOMETRICS · {overall}': 'BIOMETRIE · {overall}',
      'Select an ultimate talent in the tree and insert it into a slot.':
          'Vyber ultimátní talent ve stromu a vlož ho do slotu.',
      '{title} · active ({gains})': '{title} · aktivní ({gains})',
      '{title} · needs {pct}% of branch ({gains})':
          '{title} · potřebuje {pct}% větve ({gains})',
      '{title} · each branch must have {pct}% ({gains})':
          '{title} · každá větev musí mít {pct}% ({gains})',
      'Unsaved Changes': 'Neuložené změny',
      'Invested points will be lost if you leave now.':
          'Investované body se ztratí, pokud teď odejdeš.',
      'LEAVE WITHOUT SAVING': 'ODEJÍT BEZ ULOŽENÍ',
      'Name Build': 'Pojmenuj build',
      'Sprinter, Distance runner…': 'Sprinter, Vytrvalec…',
      'SAVE': 'ULOŽIT',
      '{n} point|{n} points|{n} points': '{n} bod|{n} body|{n} bodů',
      '{n} coin|{n} coins|{n} coins': '{n} mince|{n} mince|{n} mincí',
      '{n} node|{n} nodes|{n} nodes': '{n} uzel|{n} uzly|{n} uzlů',
      'Curved carbon plate with tungsten carbide micro-spikes for maximum kinetic energy return.':
          'Zakřivená karbonová deska s mikrohroty z wolframokarbidu pro maximální návratnost kinetické energie.',
      'Hydrophobic nano-fiber with sharkskin texture for radical turbulence reduction in sprints above 10 m/s.':
          'Hydrofobní nano-vlákno s texturou žraločí kůže pro radikální snížení turbulence při sprintech nad 10 m/s.',
      'High-speed PPG and ECG sensor at 200 Hz for instant parasympathetic recovery detection.':
          'Vysokorychlostní PPG a EKG senzor s kmitočtem 200 Hz pro okamžitou detekci parasympatického zotavení.',
      'Experimental fiberglass with graphene core engineered for extreme angular loads during takeoff.':
          'Experimentální sklolaminát s grafenovým jádrem vyvinutý pro extrémní úhlové přetížení při odrazu.',
      'Pneumatic compression chamber at -15 °C to accelerate blood lactate clearance by 55%.':
          'Pneumatická kompresní komora s teplotou -15 °C pro zkrácení clearance krevního laktátu o 55 %.',
      'Mobile mask with regulated oxygen fraction to accelerate ATP resynthesis after intense intervals.':
          'Mobilní maska s regulací frakce kyslíku pro urychlení resyntézy ATP po náročných intervalech.',
      'Geometrically optimized Grade 5 titanium needles reducing shear friction in turns.':
          'Geometricky optimalizované jehly z titanu Grade 5 snižující smykové tření v zatáčkách.',
      'Heads-up display projecting split times and heart rate directly into runner field of view.':
          'Průhledový displej s promítáním split-časů a tepové frekvence přímo do zorného pole běžce.',
      'No achievements found': 'Nebyly nalezeny žádné úspěchy',
      'Race and complete training sessions to unlock honors and awards.':
          'Závoďte a dokončujte tréninky k odemykání čestných ocenění.',
      'First Victory': 'První vítězství',
      'Win your first career race.': 'Vyhraj svůj první závod v kariéře.',
      'In Form': 'Ve formě',
      'Win 5 races in total.': 'Vyhraj celkem 5 závodů.',
      'Local Hero': 'Místní hrdina',
      'Gain 100 fans in the community.': 'Získej 100 fanoušků v komunitě.',
      'Rising Star': 'Vycházející hvězda',
      'Reach 1,000 fans.': 'Dosáhni hranice 1 000 fanoušků.',
      'Getting Serious': 'Začíná to být vážné',
      'Reach prestige level 5.': 'Dosáhni úrovně prestiže 5.',
      'Personal Best': 'Osobní rekord',
      'Set a new personal best (PB).': 'Zaběhni nový osobní rekord (PB).',
      'Athlete Stats': 'Statistiky atleta',
      'App Synchronization': 'Synchronizace aplikací',
      'CYBER-RUNNER': 'KYBER-BĚŽEC',
      'CRYSTALS': 'KRYSTALY',
      'DAILY STREAK: {days} DAYS': 'DENNÍ SÉRIE: {days} DNŮ',
      'Bonus: +{bonus}% Bio-XP multiplier': 'Bonus: +{bonus}% Bio-XP násobič',
      'CYCLE SHIELD': 'OCHRANA CYKLU',
      'Inventory: {count} pcs': 'Inventář: {count} ks',
      'CYBERNETIC BIOMETRIC AVATAR': 'KYBERNETICKÝ BIOMETRICKÝ AVATAR',
      '3D visualization of runner energy aura':
          '3D vizualizace energetické aury běžce',
      'BOOST: {seconds}s': 'BOOST: {seconds}s',
      'RESET CAMERA': 'RESET KAMERY',
      'DRAG TO ROTATE 3D ORBIT': 'TAŽENÍM OTÁČEJTE 3D ORBITU',
      'ACTIVE EFFECT: MITOCHONDRIAL REGENERATION':
          'AKTIVNÍ EFEKT: MITOCHONDRIÁLNÍ REGENERACE',
      'Aura exhibits standard baseline homeostasis. Brew a potion to charge shield.':
          'Aura vykazuje standardní klidovou homeostázu. Uvařte lektvar k nabití štítu.',
      'DAILY BIOMETRIC RESEARCH QUESTS': 'DENNÍ BIOMETRICKÉ VÝZKUMNÉ ÚKOLY',
      'TODAY': 'DNES',
      'Mitochondrial Zone Training': 'Mitochondriální zónový trénink',
      'Run 15 minutes in aerobic Zone 2 to stimulate mitochondrial density.':
          'Běhejte 15 minut v aerobní Zóně 2 pro stimulaci hustoty mitochondrií.',
      'CNS Coherence Resonator': 'CNS Koherenční rezonátor',
      'Achieve 85% cardiorespiratory stability in a 1-minute breath trainer.':
          'Dosáhněte 85% kardiorespirační stability v 1-minutovém dechovém trenažéru.',
      'Regeneration Potion Synthesis': 'Syntéza regeneračního lektvaru',
      'Brew an anti-inflammatory muscle recovery gel in the alchemical cauldron.':
          'Uvařte v alchymistickém kotlíku protizánětlivý gel pro svalovou obnovu.',
      'CLAIM': 'ZÍSKAT',
      'DONE': 'HOTOVO',
      'SIMULATE EXERCISE': 'SIMULOVAT CVIK',
      'MITOCHONDRIAL CAULDRON (POTION BREW)':
          'MITOCHONDRIÁLNÍ KOTLÍK (POTION BREW)',
      'ALCHEMY': 'ALCHYMIE',
      'Brew potions by consuming herbs gathered from your active routes to trigger temporary recovery boosts.':
          'Uvařte si lektvar spotřebou nasbíraných bylin z vašich aktivních tréninkových tras k nabití dočasných regeneračních boostů.',
      'Herb 1 (Base):': 'Bylina 1 (Základ):',
      'Herb 2 (Catalyst):': 'Bylina 2 (Katalyzátor):',
      'Ginger (Stamina)': 'Zázvor (Stamina)',
      'Blueberries (Antiox)': 'Borůvky (Antiox)',
      'Turmeric (Shield)': 'Kurkuma (Shield)',
      'BREWING: {progress}%': 'VAŘENÍ: {progress}%',
      'BREW POTION (REGEN BOOST)': 'UVAŘIT LEKTVAR (REGEN BOOST)',
      'ACTIVE RAID': 'AKTIVNÍ NÁJEZD',
      'Defeat the Weekly Boss together with your entire guild by contributing running kilometers and unlocked biometric crystals.':
          'Společně s celým cechem porážejte Weekly Bosse přispíváním naběhaných kilometrů a odemčených biometrických krystalů.',
      'Raid ends in: 2d 14h 22m': 'Nájezd končí za: 2d 14h 22m',
      'RELEASE ENERGY (-5 crystals)': 'VYPUSTIT ENERGII (-5 krystalů)',
      'TOP GUILD CONTRIBUTORS (KILOMETERS & RESONANCE):':
          'TOP PŘISPĚVATELÉ CECHU (KILOMETRY & REZONANCE):',
      'You (NeonStrider)': 'Vy (NeonStrider)',
      '✨ Quest "{title}" completed! You earned +{xp} Bio-XP and +{crystals} Cyber-Crystals!':
          '✨ Úkol "{title}" dokončen! Získali jste +{xp} Bio-XP a +{crystals} Kyber-Krystalů!',
      '👑 LEVEL UP! Your Academy Level increased! Unlocked new talents.':
          '👑 RATING UP! Vaše Úroveň Akademie vzrostla! Odemykáte nové talenty.',
      '🛡️ Streak Shield ACTIVATED! Your {days}-day streak is protected for 24 hours.':
          '🛡️ Streak Shield AKTIVOVÁN! Vaše {days}-denní série je chráněna před vynecháním po dobu 24 hodin.',
      '🧪 Potion Brewed: {name}! (+15% Stamina Recovery active)':
          '🧪 Potion Uvařen: {name}! (+15% Stamina Recovery aktivní)',
      '❌ Insufficient Cyber-Crystals to release clan energy.':
          '❌ Nedostatek Kyber-Krystalů k uvolnění klanové energie.',
      'Clan Endurance Potion ({ing1} + {ing2})':
          'Lektvar klanové vytrvalosti ({ing1} + {ing2})',
      'Campus Stadium': 'Stadion kampusu',
      'Upgrade Laboratory': 'Laboratoř vylepšení',
      'Records Museum': 'Muzeum rekordů',
      'Recover Clinic': 'Regenerační klinika',
      'Diet Kitchen': 'Dietní kuchyně',
      'Wind Tunnel': 'Aerodynamický tunel',
      'Altitude Vault': 'Hypoxický trezor',
      'Focus Temple': 'Chrám soustředění',
      'Guild Hall': 'Cechovní síň',
      'Open Boutique': 'Otevřít butik',
      'Hall of Records': 'Síň slávy a rekordů',
      'Cadence Tunnel': 'Rytmický tunel',
      'Cyber Nexus': 'Kybernetický nexus',
      'Guild Fortress': 'Cechovní pevnost',
      'Event: {event}': 'Disciplína: {event}',
      'Strategy: {strat}': 'Strategie: {strat}',
      'Atmosphere: {atm}': 'Atmosféra: {atm}',
      'Form: {form}%': 'Forma: {form}%',
      'Wins: {n}': 'Vítězství: {n}',
      'Podiums: {n}': 'Pódia: {n}',
      'Launch the race simulator directly from the safe hub.':
          'Spusťte simulátor závodu přímo z bezpečného kampusu.',
      'Review recovery, mechanics and progression in a stable text-first mode.':
          'Prohlédněte si regeneraci, mechaniku a postup ve stabilním režimu.',
      'Browse style, identity and gear concepts without the heavy renderer.':
          'Prohlížejte styl, identitu a prémiovou výbavu bez náročného renderování.',
      'Read legacy, achievements and season progress in safe mode.':
          'Prohlédněte si síň slávy, trofeje a sezónní postup v bezpečném režimu.',
      'Relax and release muscle tension with the breath-sync mini-game.':
          'Uvolněte svalové napětí a regenerujte v dechové synchronizační minihře.',
      'Customize fueling plans and analyze glycemic curve trends.':
          'Přizpůsobte si výživové plány a analyzujte trendy glykemické křivky.',
      'Run cadence-assist intervals in the visual rhythm simulator.':
          'Běhejte kadenční intervaly ve vizuálním rytmickém simulátoru.',
      'Train VO2 max aerobic base and trigger hematocrit stimulus.':
          'Trénujte aerobní základ VO2 max a získejte hematokritový stimul.',
      'Calibrate deep focus with custom binaural ambient soundscapes.':
          'Zkalibrujte hluboké soustředění a meditaci v kybernetickém nexu.',
      'Coordinate club wars, co-op raids, and share Kudos with friends.':
          'Koordinujte klubové války, kooperativní nájezdy a sdílejte Kudos s přáteli.',
      'Meets': 'Mítinky',
      'Simulate Meet': 'Simulovat mítink',
      'Prize Purse': 'Finanční odměny',
      'Diamond Trophy': 'Diamantová trofej',
      'Points Table': 'Tabulka bodů',
      'Next Meet': 'Další mítink',
      'Simulate Race': 'Simulovat závod',
      'Diamond League Champion': 'Šampion Diamantové ligy',
      'Congratulations! You won the Diamond Trophy.':
          'Gratulace! Vyhrál jsi Diamantovou trofej.',
      'Finish: {place} ({pts} pts, {prize})':
          'Cíl: {place} ({pts} b., {prize})',
      'Qualified': 'Kvalifikován',
      'Not Qualified': 'Nekvalifikován',
      'FREE TIER': 'BEZPLATNÁ VERZE',
      'Biometrics & workout sync': 'Biometrie a synchronizace tréninků',
      'Steps, Sleep, HRV & Workouts': 'Kroky, spánek, HRV a tréninky',
      'Workouts from Apple Health, Garmin, and Strava automatically sync to your athletic profile.':
          'Tréninky z Apple Health, Garminu a Stravy se automaticky synchronizují do vašeho profilu.',
      'Write workouts to Apple Health': 'Zapisovat tréninky do Apple Health',
      'Write workouts to Health Connect':
          'Zapisovat tréninky do Health Connect',
      'Automatically save finished GPS runs to Health':
          'Automaticky uloží dokončené GPS běhy do Zdraví',
      'Share Performance Card': 'Sdílet výkonnostní kartu',
      'Send to Watch': 'Odeslat do hodinek',
      'Plan tomorrow': 'Naplánovat zítřek',
      'Close fuel gap': 'Doplnit energii',
      'Back this session with recovery fuel and hydration.':
          'Podpoř tento trénink regeneračním jídlem a hydratací.',
      'Keep the next session supported with cleaner fuel timing.':
          'Načasuj doplnění energie i před dalším tréninkem.',
      'Protect recovery': 'Chránit regeneraci',
      'Tune the notes': 'Doplnit poznámky',
      'Longer load means tomorrow should stay supportive.':
          'Vyšší zátěž znamená zítra zvolnit a podpořit regeneraci.',
      'Capture the session context while it is still fresh.':
          'Zapiš si pocity z tréninku, dokud jsou čerstvé.',
      'Check whether discipline, protein or recovery is the next repeatable edge.':
          'Zkontroluj, jestli je tvou další výhodou disciplína, bílkoviny nebo regenerace.',
      'Reachable & synced': 'Dosažitelné a synchronizované',
      'Paired, app installed': 'Spárováno, aplikace nainstalována',
      'Paired, install Watch app':
          'Spárováno — nainstalujte aplikaci do hodinek',
      'Not paired': 'Nespárováno',
      'Sync': 'Synchronizovat',
      'Watch workout saved': 'Trénink z Apple Watch byl uložen',
      'Apple Watch synced': 'Apple Watch byly synchronizovány',
      'APPLE METRICKIT DIAGNOSTICS': 'DIAGNOSTIKA APPLE METRICKIT',
      'Clear Outbox': 'Vyčistit frontu',
      'MetricKit outbox cleared': 'Fronta MetricKit byla vyčištěna',
      'Cloud endpoint not configured': 'Cloudový server není nakonfigurován',
      'Local development backend active': 'Aktivní lokální vývojový server',
      'MONDAY': 'PONDĚLÍ',
      'TUESDAY': 'ÚTERÝ',
      'WEDNESDAY': 'STŘEDA',
      'THURSDAY': 'ČTVRTEK',
      'FRIDAY': 'PÁTEK',
      'SATURDAY': 'SOBOTA',
      'SUNDAY': 'NEDĚLE',
      'JANUARY': 'LEDNA',
      'FEBRUARY': 'ÚNORA',
      'MARCH': 'BŘEZNA',
      'APRIL': 'DUBNA',
      'MAY': 'KVĚTNA',
      'JUNE': 'ČERVNA',
      'JULY': 'ČERVENCE',
      'AUGUST': 'SRPNA',
      'SEPTEMBER': 'ZÁŘÍ',
      'OCTOBER': 'ŘÍJNA',
      'NOVEMBER': 'LISTOPADU',
      'DECEMBER': 'PROSINCE',
      'Mon': 'Po',
      'Tue': 'Út',
      'Wed': 'St',
      'Thu': 'Čt',
      'Fri': 'Pá',
      'Sat': 'So',
      'Sun': 'Ne',
      'Monday': 'Pondělí',
      'Tuesday': 'Úterý',
      'Wednesday': 'Středa',
      'Thursday': 'Čtvrtek',
      'Friday': 'Pátek',
      'Saturday': 'Sobota',
      'Sunday': 'Neděle',
      'Good morning': 'Dobré ráno',
      'Good afternoon': 'Dobré odpoledne',
      'Good evening': 'Dobrý večer',
      'Predictor': 'Prediktor',
      'Shoes': 'Obuv',
      'Smartwatch': 'Hodinky',
      'DAILY STRAIN & RECOVERY': 'DENNÍ STRAIN & REGENERACE',
      'WAITING FOR SENSOR DATA': 'ČEKÁ NA DATA ZE SENZORU',
      'Connect Apple Health or a smartwatch for real recovery and strain scores.':
          'Připoj Apple Health nebo chytré hodinky pro reálné skóre regenerace a zátěže.',
      'READY TO PERFORM': 'PŘIPRAVEN NA ZÁTĚŽ',
      'MAINTENANCE MODE': 'UDRŽOVACÍ REŽIM',
      'RECOVERY NEEDED': 'POTŘEBA REGENERACE',
      'Target strain: {min} - {max}': 'Cílový strain: {min} – {max}',
      'baseline {value}': 'norma {value}',
      'Sleep': 'Spánek',
      'debt +{min}m': 'dluh +{min}m',
      'recovered': 'zotaveno',
      'Recovery jog Z1 (Smart Coach)': 'Regenerační klus Z1 (Smart Coach)',
      'Adapted from morning biometrics and muscle fatigue to restore parasympathetic recovery and clear lactate.':
          'Adaptováno podle ranní biometrie a svalové únavy pro obnovu parasympatiku a odplavení laktátu.',
      'Today adapted for recovery': 'Dnešek adaptován na regeneraci',
      'Plan adjusted to an easy Z1 recovery jog.':
          'Plán byl upraven na volný klus Z1.',
      'Electrolyte hydration and light recovery nutrition.':
          'Hydratace s elektrolyty a lehká regenerační strava.',
      "Today's workout saved as an easy recovery jog. Fuel: {hint}":
          'Dnešní trénink uložen jako lehký regenerační klus. Palivo: {hint}',
      "Today's workout saved as an easy recovery jog.":
          'Dnešní trénink byl uložen jako lehký regenerační klus.',
      'Morning coach adaptation: Low recovery / fatigue detected':
          'Ranní adaptace trenéra: Nízká regenerace / detekovaná únava',
      'Recovery shield activated! Your streak is protected today.':
          'Regenerační štít aktivován! Série je dnes chráněna.',
      'Shield was already activated today or has been used.':
          'Štít již byl dnes aktivován nebo je vyčerpán.',
      'Pre-run setup': 'Předstartovní příprava',
      'Choose footwear, pace, and options': 'Výběr obuvi, tempa a parametrů',
      'GPS ready': 'GPS aktivní',
      'DEFAULT RUNNING SHOES': 'VÝCHOZÍ OBUV PRO BĚH',
      'Change shoes': 'Změnit boty',
      'Standard training shoes': 'Standardní tréninkové boty',
      'Logged {dist} km / max {max} km': 'Natočeno {dist} km / max {max} km',
      'Ready to record': 'Připraveno k záznamu',
      'WORKOUT TYPE': 'TYP TRÉNINKU',
      'Free run': 'Volný běh',
      'Pacer pace': 'Pacer tempo',
      'Intervals': 'Intervaly',
      'CADENCE METRONOME (SPM)': 'METRONOM KADENCE (SPM)',
      'OFF': 'VYPNUTO',
      '{spm} SPM': '{spm} KROKŮ/MIN',
      'Off': 'Vypnuto',
      'RUN NOW': 'VYBĚHNOUT TEĎ',
      'Audio Coach & Pacing': 'Audio kouč & Pacing',
      'Voice pace cues and cadence metronome':
          'Hlasové tempo a metronom kadence',
      'Smart Audio Ducking': 'Inteligentní Ducking',
      'Music automatically lowers to 20% during split and pace alerts.':
          'Hudba se automaticky ztlumí na 20 % při hlášení splitů a korekce tempa.',
      'STEP CADENCE METRONOME (SPM)': 'METRONOM KADENCE KROKŮ (SPM)',
      'Sample cue: Pace four fifty-five per kilometer, staying in zone two.':
          'Zkušební hlášení: Tempo čtyři padesát pět na kilometr, držíš zónu dva.',
      'Speaking...': 'Hlásím...',
      'Test voice cue (TTS)': 'Otestovat hlasový pokyn (TTS)',
      'Pacer & split calculator': 'Pacer & kalkulačka temp',
      'Convert splits and target race times':
          'Přepočet splitů a cílových časů závodu',
      'Audio coach': 'Audio kouč',
      'Voice pace and heart-rate zone alerts':
          'Hlasové hlášení tempa a tepových zón',
      'Route planner': 'Plánovač tras',
      "Maps and loops for today's run": 'Mapy a okruhy pro dnešní běh',
      'RUNNING TOOLS': 'BĚŽECKÉ NÁSTROJE',
      'More metrics & activity': 'Další metriky & aktivita',
      'Pro Lab & Tools': 'Pro Lab & Nástroje',
      'Deep performance labs, biofeedback & command deck':
          'Hluboké laboratoře, biofeedback & command deck',
      'More metrics & recent activity': 'Další metriky & poslední aktivita',
      'Load • Predictor • Shoes • Smartwatch':
          'Zátěž • Prediktor • Obuv • Hodinky',
      'Adjust today': 'Upravit dnešek',
      'Fuel: {hint}': 'Palivo: {hint}',
      "On today's schedule": 'Dnes v plánu',
      'DISTANCE': 'VZDÁLENOST',
      'TARGET PACE': 'CÍLOVÉ TEMPO',
      'EST. TIME': 'ODHAD ČASU',
      'ALERT: ELEVATED NIGHTTIME RESPIRATION': 'VÝSTRAHA: ZVÝŠENÝ NOČNÍ DECH',
      'COACH ADAPTATION: LOW RECOVERY ({score}%)':
          'ADAPTACE TRENÉRA: NÍZKÉ RECOVERY ({score}%)',
      'Overnight respiratory rate suggests possible illness. Hard training is not recommended.':
          'Noční dechová frekvence naznačuje možnou infekci. Nedoporučujeme náročný trénink.',
      'Your autonomic nervous system shows high fatigue. We recommend an easy recovery jog or activating your Rest Shield today.':
          'Autonomní nervový systém vykazuje silný útlum. Místo náročného tréninku doporučujeme lehký regenerační pohyb nebo aktivaci štítu volna.',
      'Switch to Z1 jog': 'Přepnout na klus Z1',
      'Activate rest shield': 'Aktivovat štít volna',
      'Start workout': 'Zahájit trénink',
      'RECOVERY SHIELD': 'REGENERAČNÍ ŠTÍT',
      'SUPERCOMPENSATION': 'SUPERKOMPENZACE',
      'Your body is supercompensating fatigue and building mitochondria today.':
          'Tělo dnes superkompenzuje únavu a buduje mitochondrie.',
      'Recovery Shield active. Muscle fibers and cellular enzymes are adapting recent training load into higher fitness today. Take full rest or opt for an easy shakeout jog by feel.':
          'Regenerační štít aktivní. Svalová vlákna a buněčné enzymy dnes adaptují tréninkovou zátěž na vyšší výkonnostní úroveň. Můžeš si dopřát úplný odpočinek, nebo zvolit lehký regenerační výklus podle pocitu.',
      'Recovery & Sleep': 'Regenerace & Spánek',
      'Quality protein, hydration, and deep sleep for anabolic restoration.':
          'Kvalitní bílkoviny, hydratace a hluboký spánek pro anabolickou obnovu.',
      'Easy recovery shakeout': 'Volný regenerační výklus',
      'Zone 1 (below 65% HRmax) to flush metabolites and stimulate blood flow.':
          'Zóna 1 (pod 65 % HRmax) pro odplavení metabolitů a aktivní prokrvování.',
      'Start free run': 'Zahájit volný běh',
      'Training Plan': 'Tréninkový plán',
      'WEEKLY VOLUME': 'TÝDENNÍ OBJEM',
      '0 RUNS': '0 BĚHŮ',
      'No run logged today yet. Recovery in progress.':
          'Dnes zatím žádný běh. Tělo regeneruje.',
      'No workout recorded on this day.':
          'V tento den nebyl zaznamenán žádný trénink.',
      'Go run': 'Vyběhnout',
      'Weekly goal': 'Týdenní cíl',
      'Weekly distance goal': 'Týdenní cíl kilometrů',
      'RECENT ACTIVITY': 'POSLEDNÍ AKTIVITA',
      'Fully recovered • Ready for load':
          'Tělo plně zregenerováno • Připraven k zátěži',
      'Post-run recovery: {hours}h remaining':
          'Regenerace po běhu: zbývá {hours} h',
      'FIRST RUN': 'PRVNÍ BĚH',
      'Ready': 'Připraveno',
      'Head out for your first run': 'Vyraz na svůj první běh',
      'Track your route, pace, and heart rate with Runcyra GPS or import past activities from Strava, Garmin, or GPX files.':
          'Zaznamenej trasu, tempo a tep s Runcyra GPS trackerem nebo importuj své předchozí aktivity ze Strava, Garmin či GPX souboru.',
      'Start GPS run': 'Spustit GPS běh',
      'Log workout manually': 'Zadat trénink ručně',
      'Start Run': 'Start běhu',
      'Tools': 'Nástroje',
      'Ad-free experience': 'Zcela bez reklam',
      'Removes all AdMob banners, interstitials, and sponsored video placements.':
          'Odstranění všech AdMob bannerů, interstitials a sponzorovaných video zón.',
      'Double Sync & XP Boost': 'Double Sync & XP Boost',
      'Double recovery speed and Energy Coins from calories burned in real training.':
          'Dvojnásobná regenerace a herní mince ze spálených kalorií při reálném tréninku.',
      'Weather & Unlimited Logging': 'Základní počasí & Logování',
      'Live meteorological insights for every workout without daily limits.':
          'Zobrazování meteorologických dat bez jakýchkoliv omezení.',
      'Advanced training metrics': 'Pokročilé tréninkové metriky',
      'Pace zones, VO2max estimates, recovery readiness, and detailed load analysis.':
          'Tempové zóny, kalkulace VO2max, odhady regenerace a podrobné analýzy zátěže.',
      'Satellite & terrain maps': 'Satelitní & terénní mapy',
      'Satellite imagery, topographic layers, and a personal heatmap of all your runs.':
          'Satelitní snímky, topografické vrstvy a osobní heatmapa všech tvých běhů.',
      'Widget Studio Pro': 'Widget Studio Pro',
      'Create and export high-resolution 9:16 run infographics for social sharing.':
          'Tvorba a export luxusních 9:16 infografik z tvých běhů pro Instagram/TikTok.',
      'All PLUS benefits included': 'Všechny výhody PLUS',
      'Zero ads, XP boost, and unlimited workout logging without restrictions.':
          'Vypnuté reklamy, XP booster a neomezené logování bez jakýchkoliv limitů.',
      'All PRO & PLUS benefits included': 'Všechny výhody PRO & PLUS',
      'Complete ad-free experience, satellite maps, Widget Studio, and XP boosters.':
          'Kompletní balíček bez reklam, satelitní mapy, Widget Studio a XP boostery.',
      'Bioenergetics & Lactate Models': 'Bioenergetika & Laktátové modely',
      'Peronnet-Thibault metabolic curves, anaerobic capacity, and race predictions.':
          'Peronnet-Thibault metabolické křivky, anaerobní kapacita a přesné predikce maratonu.',
      'VIP Olympic Gold Status': 'VIP Zlatý olympijský status',
      'Gold leaderboard styling and an exclusive champion badge on your profile.':
          'Zlaté jméno v globálních žebříčcích a exkluzivní odznak šampiona na profilu.',
      'Monthly Diamonds & Coins Grant': 'Měsíční příděl diamantů & mincí',
      '500 diamonds + 50,000 Energy Coins every month to unlock premium gear.':
          '500 diamantů + 50 000 Energy Coins každý měsíc pro odemykání prémiového gearu.',
      'Purchase failed or was cancelled. Please try again.':
          'Nákup se nezdařil nebo byl zrušen. Zkuste to prosím znovu.',
      'Purchase was cancelled.': 'Nákup byl zrušen.',
      'Disable Offline Mode to verify your account before subscribing.':
          'Před aktivací předplatného vypněte Offline režim pro ověření účtu.',
      'Disable Offline Mode to verify your account before restoring purchases.':
          'Před obnovením nákupů vypněte Offline režim pro ověření účtu.',
      'Go Online & Retry': 'Přejít online a zkusit znovu',
      'Account verification expired. Re-verify your sign-in to complete the subscription.':
          'Platnost ověření účtu vypršela. Pro dokončení předplatného se znovu ověřte.',
      'Account verification expired. Re-verify your sign-in to restore purchases.':
          'Platnost ověření účtu vypršela. Pro obnovení nákupů se znovu ověřte.',
      'Re-verify': 'Znovu ověřit',
      'No previous purchases found to restore.':
          'Nebyly nalezeny žádné minulé nákupy k obnovení.',
      'Welcome to the top! Your Runcyra ELITE account is now active. Enjoy bioenergetic models, your VIP badge, and monthly diamonds.':
          'Vítej na absolutním vrcholu! Tvůj účet Runcyra ELITE byl úspěšně aktivován. Užívej si bioenergetické modely, VIP odznak a měsíční diamantovou dotaci.',
      'Your Runcyra PRO account is now active! Enjoy advanced training metrics, premium maps, and Widget Studio.':
          'Tvůj prémiový účet Runcyra PRO byl úspěšně aktivován! Užívej si pokročilé tréninky, prémiové mapy a Widget Studio.',
      'Your Runcyra PLUS account is now active! Enjoy a completely ad-free experience with a 2x XP boost.':
          'Tvůj účet Runcyra PLUS byl úspěšně aktivován! Užívej si aplikaci zcela bez reklam s dvojnásobným XP boostem.',
      'Welcome to {tier}!': 'Vítej v klubu {tier}!',
      'START RUNNING': 'ZAČÍT BĚHAT',
      'Billed annually': 'Účtováno ročně',
      'Instant access to every feature in your selected plan.':
          'Okamžitý přístup ke všem funkcím zvoleného tarifu.',
      'Cancel in two taps with no commitments or hidden fees.':
          'Zrušení na 2 kliknutí bez závazků a skrytých poplatků.',
      'Risk-free': 'Bez rizika',
      'Full subscription control directly in the App Store.':
          'Plná kontrola a přehled předplatného v App Store.',
      'Full subscription control directly in Google Play.':
          'Plná kontrola a přehled předplatného v Google Play.',
      'HOW ACTIVATION WORKS': 'JAK PROBÍHÁ AKTIVACE',
      'Could not open the link.': 'Nepodařilo se otevřít odkaz.',
      'Absolute athletic peak': 'Absolutní sportovní vrchol',
      'Step up to elite': 'Udělej krok k elitě',
      'Run without distractions': 'Běhej bez vyrušení',
      'Runcyra ELITE': 'Runcyra ELITE',
      'Exclusive VIP access with bioenergetic analysis, lactate models, and monthly diamonds.':
          'Exkluzivní VIP přístup s bioenergetickou analýzou, laktátovými modely a měsíčním přídělem diamantů.',
      'Unlock complete scientific training, premium maps, and unlimited widgets.':
          'Odemkni kompletní vědecký trénink, prémiové mapy a neomezené widgety.',
      'Remove ads and earn XP boosts for every kilometer burned.':
          'Vypni reklamy a získej XP boosty za každý spálený kilometr.',
      'Monthly': 'Měsíčně',
      'Yearly': 'Ročně',
      'See store price': 'Cena dle obchodu',
      '/ year': '/ rok',
      '/ month': '/ měsíc',
      'Restore purchases': 'Obnovit nákupy',
      'Terms of Use': 'Podmínky použití',
      'Manage subscription in App Store': 'Spravovat předplatné v App Store',
      'Manage subscription in Google Play':
          'Spravovat předplatné v Google Play',
      'Subscription information: Payment will be charged to your Apple ID account at confirmation of purchase. Subscription automatically renews unless auto-renew is turned off at least 24 hours before the end of the current billing period. Your account will be charged for renewal within 24 hours prior to the end of the current period. You can manage or cancel your subscription anytime in your App Store account settings.':
          'Informace o předplatném: Platba bude stržena z vašeho účtu Apple ID při potvrzení nákupu. Předplatné se automaticky obnovuje, pokud není automatické obnovení vypnuto nejméně 24 hodin před koncem aktuálního zúčtovacího období. Účet bude zatížen částkou za obnovení do 24 hodin před koncem běžného období. Své předplatné můžete kdykoliv spravovat nebo zrušit v nastavení svého účtu App Store.',
      'Subscription information: Payment will be charged to your Google Play account at confirmation of purchase. Subscription automatically renews unless auto-renew is turned off at least 24 hours before the end of the current billing period. Your account will be charged for renewal within 24 hours prior to the end of the current period. You can manage or cancel your subscription anytime in your Google Play account settings.':
          'Informace o předplatném: Platba bude stržena z vašeho účtu Google Play při potvrzení nákupu. Předplatné se automaticky obnovuje, pokud není automatické obnovení vypnuto nejméně 24 hodin před koncem aktuálního zúčtovacího období. Účet bude zatížen částkou za obnovení do 24 hodin před koncem běžného období. Své předplatné můžete kdykoliv spravovat nebo zrušit v nastavení svého účtu Google Play.',
      'Secure payment processing • Cancel anytime':
          'Bezpečné zpracování plateb • Zrušení kdykoliv',
      'ACTIVATE RUNCYRA ELITE': 'AKTIVOVAT RUNCYRA ELITE',
      'ACTIVATE RUNCYRA PRO': 'AKTIVOVAT RUNCYRA PRO',
      'ACTIVATE RUNCYRA PLUS': 'AKTIVOVAT RUNCYRA PLUS',
      'SIMULATION MODE': 'REŽIM SIMULACE',
      'Modeled telemetry for educational exploration — pair a live sensor for measured readings.':
          'Modelovaná telemetrie pro edukační účely — pro měřená data připoj živý senzor.',
      'Plan': 'Plán',
      'Routes': 'Trasy',
      'Journal': 'Deník',
      'Add meal': 'Přidat jídlo',
      'Options': 'Možnosti',
      "TODAY'S HYDRATION": 'DNEŠNÍ HYDRATACE',
      'Remove hydration log': 'Odebrat záznam hydratace',
      'Meal': 'Jídlo',
      'Recipes': 'Recepty',
      'Targets': 'Cíle',
      'RACE NUTRITION & STRATEGY': 'ZÁVODNÍ VÝŽIVA & STRATEGIE',
      'Carb, gel & hydration calculator':
          'Kalkulátor sacharidů, gelů a hydratace',
      'TARGET INTAKE': 'CÍLOVÝ PŘÍJEM',
      'SWEAT SODIUM': 'POTNÍ SODÍK',
      'Individual': 'Individuální',
      'CARB LOADING': 'SUPERKOMPENZACE',
      '3 days': '3 dny',
      'Race strategy & carbs': 'Závodní strategie & sacharidy',
      'Meal type': 'Výběr chodu',
      'Quantity': 'Množství',
      'Recalculated calories:': 'Přepočtené kalorie:',
      'SPORTS FUEL • {type}': 'SPORTOVNÍ PALIVO • {type}',
      'Apply targets for today': 'Aplikovat cíle pro dnešek',
      "Sports targets for today's training have been applied.":
          'Sportovní cíle pro dnešní trénink byly aplikovány.',
      'Check your connection or try reloading your profile.':
          'Zkontroluj připojení nebo zkus profil načíst znovu.',
      'My training QR code': 'Můj tréninkový QR kód',
      'Loading history...': 'Načítá se historie...',
      'Loading equipment stats...': 'Načítají se statistiky vybavení...',
      'Custom profile': 'Vlastní profil',
      'Fitness & recovery, Readiness: {value}':
          'Kondice a regenerace, Připravenost: {value}',
      'Awaiting data': 'Čeká na data',
      '{count} pairs': '{count} párů',
      'Diagnostics & Tests': 'Diagnostika & testy',
      'Settings & Connected Services': 'Nastavení a propojené služby',
      '{years} yrs': '{years} let',
      'Change profile photo': 'Změnit profilovou fotku',
      'Edit name': 'Upravit jméno',
      'Profile settings': 'Nastavení profilu',
      'Followers': 'Sledujících',
      'Search settings...': 'Hledat v nastavení...',
      'Clear filter': 'Vymazat filtr',
      'Redirect succeeded, but the authorization code could not be exchanged for an access token:':
          'Přesměrování proběhlo, ale autorizační kód se nepodařilo vyměnit za přístupový token:',
      'Most common cause: Strava rejected app verification (Client Secret expired or was regenerated on strava.com), or the local backend server is not running.':
          'Nejčastější příčina: Strava zamítla ověření aplikace (Client Secret vypršel nebo byl na strava.com přegenerován), případně neběží lokální backend server.',
      'Enter Client Secret': 'Zadat Client Secret',
      'Strava Client Secret': 'Strava Client Secret',
      'Enter the current Client Secret from your Strava developer account (strava.com/settings/api):':
          'Zadejte aktuální Client Secret z vašeho Strava vývojářského účtu (strava.com/settings/api):',
      'Paste Client Secret code': 'Vložte kód Client Secret',
      'Strava Client Secret saved successfully! Try authorizing again.':
          'Strava Client Secret byl úspěšně uložen! Nyní se zkuste znovu autorizovat.',
      'Connect {service}': 'Propojit {service}',
      'Choose a pairing method to sync steps, sleep, HRV, and workouts.':
          'Vyberte způsob spárování pro synchronizaci kroků, spánku, HRV a tréninků.',
      'Allow access to {service}': 'Povolit přístup k {service}',
      'Sandbox test mode': 'Testovací režim (Sandbox)',
      '{service} connected successfully (Sandbox mode).':
          '{service} úspěšně propojeno (Sandbox režim).',
      'Error connecting {service}: {error}':
          'Chyba při propojování {service}: {error}',
      'Disconnect {service}?': 'Odpojit {service}?',
      'Stops syncing biometric data and workouts from {service}. Previously stored data in the app will be preserved.':
          'Zastaví synchronizaci biologických dat a tréninků z {service}. Dříve uložená data v aplikaci zůstanou zachována.',
      'Disconnect {service}': 'Odpojit {service}',
      'No section matches "{query}"': 'Žádná sekce neodpovídá „{query}“',
      'Help & Support': 'Nápověda a podpora',
      'Support: {email}': 'Podpora: {email}',
      '({sign}{grade}% grade)': '({sign}{grade}% sklon)',
      '+{km} km added to {name}': '+{km} km přičteno k {name}',
      'AHEAD': 'NAPŘED',
      'AVG PACE': 'PRŮM. TEMPO',
      'Actionable Nutrition Cues': 'Praktická výživová doporučení',
      'Active & synced': 'Aktivní a synchronizováno',
      'Active bike for ride': 'Aktivní kolo pro jízdu',
      'Active guided route {name}': 'Aktivní vodicí trasa {name}',
      'Active shoes for run': 'Aktivní vybavení pro běh',
      'Activity': 'Aktivita',
      'Add a new bike': 'Přidat nové kolo',
      'Add active shoes': 'Přidat aktivní obuv',
      'Add bike': 'Přidat kolo',
      'Add new running shoes': 'Přidat novou běžeckou obuv',
      'Add new shoes': 'Přidat novou obuv',
      'Add running shoes': 'Přidat běžeckou obuv',
      'Auto-Pause active — waiting for movement':
          'Auto-Pause aktivní — čekám na pohyb',
      'Automatically links to recording and wear tracking.':
          'Automaticky se propojí se záznamem a hlídáním opotřebení.',
      'BEHIND': 'POZADU',
      'Back to workout': 'Zpět k tréninku',
      'Bike name': 'Název kola',
      'CADENCE': 'KADENCE',
      'CADENCE METRONOME': 'METRONOM KADENCE',
      'Capture rejected by anti-cheat.': 'Zábor zamítnut anti-cheatem.',
      'Center map on location': 'Vycentrovat mapu na polohu',
      'Connect HR chest strap (BLE)': 'Připojit hrudní pás (BLE)',
      'Discard workout recording': 'Zahodit záznam tréninku',
      'Distance will be automatically added to the selected bike after saving.':
          'Po uložení aktivity se kilometry automaticky přičtou vybranému kolu.',
      'Distance will be automatically added to the selected shoes after saving.':
          'Po uložení aktivity se kilometry automaticky přičtou vybrané obuvi.',
      'ELEVATION': 'PŘEVÝŠENÍ',
      'EMPIRE EXPANDED!': 'IMPÉRIUM ROZŠÍŘENO!',
      'Elliptical': 'Eliptický trenažér',
      'Enable Live Beacon': 'Zapnout Live Beacon',
      'Export GPX': 'Exportovat GPX',
      'Failed to save gear: {error}': 'Nepodařilo se uložit vybavení: {error}',
      'Finish workout?': 'Dokončit trénink?',
      'Football': 'Fotbal',
      'Free run (no intervals)': 'Volný běh (bez intervalů)',
      'GPX export failed: {error}': 'Export GPX selhal: {error}',
      'GPX file does not contain a valid route.':
          'GPX soubor neobsahuje platnou trasu.',
      'GPX import failed: {error}': 'Import GPX selhal: {error}',
      'GPX route: {name}': 'GPX trasa: {name}',
      'Guided route "{name}" active ({km} km)':
          'Vodicí trasa „{name}“ aktivní ({km} km)',
      'HEART RATE': 'SRDEČNÍ TEP',
      'Hide map': 'Skrýt mapu',
      'Hike': 'Turistika',
      'Hold to finish': 'Podržet pro cíl',
      'Hold to finish ({s}s)': 'Držte pro cíl ({s}s)',
      'Hold to unlock': 'Podrž pro odemčení',
      'Hydration & climate strategy': 'Strategie hydratace & klima',
      'Import GPX file': 'Importovat GPX soubor',
      'Interrupted run found': 'Nalezen přerušený běh',
      'Interval guide': 'Intervalový průvodce',
      'LOCKED • AUTO-PAUSE': 'ZAMČENO • AUTO-PAUSE',
      'Lap (LAP)': 'Mezičas (LAP)',
      'Lap {label} recorded': 'Mezičas {label} zaznamenán',
      'Leave screen': 'Opustit obrazovku',
      'Leave this screen? Recording will continue in the background or you can stop it.':
          'Chcete opustit obrazovku? Záznam poběží na pozadí, nebo jej můžete ukončit.',
      'Live Beacon ({status})': 'Live Beacon ({status})',
      'Live Beacon requires an active backend and internet connection.':
          'Live Beacon vyžaduje aktivní připojení k backendu a internetu.',
      'Live Beacon stopped.': 'Live Beacon byl zastaven.',
      'Live sharing on route': 'Živé sdílení na trati',
      'Lock': 'Zamknout',
      'Loop closed • +{area}': 'Smyčka uzavřena • +{area}',
      'Mountain Bike': 'Horské kolo',
      'Movement resumed — tracking continues':
          'Pohyb obnoven — měření pokračuje',
      'NEW TERRITORY CAPTURED!': 'NOVÉ ÚZEMÍ ZABRÁNO!',
      'Next 1.0 km split: {m} / 1000 m': 'Další 1.0 km split: {m} / 1000 m',
      'No gear selected': 'Bez vybraného vybavení',
      'No saved routes yet. Save one in Route Planner or upload a GPX file above.':
          'Zatím nemáš žádné uložené trasy. Ulož si trasu v Plánovači tras nebo nahraj GPX soubor výše.',
      'Off +{m} m': 'Mimo +{m} m',
      'Off route ({meters} m). Return to line.':
          'Mimo trasu ({meters} m). Vrať se na linii.',
      'Offline – location not sent': 'Offline – poloha se neodesílá',
      'PACE': 'TEMPO',
      'PAUSED': 'POZASTAVENO',
      'Planned route': 'Naplánovaná trasa',
      'Please enter gear name.': 'Zadej prosím název vybavení.',
      'RECORDING RUN': 'ZÁZNAM BĚHU',
      'RUN CADENCE': 'KADENCE BĚHU',
      'Race Pacing Strategizer': 'Plánovač tempa závodu',
      'Race pace strategy': 'Strategie tempa závodu',
      'Recommended lifespan (km)': 'Doporučená životnost (km)',
      'Remaining {rem} km of {tot} km': 'Zbývá {rem} km z {tot} km',
      'Rename': 'Přejmenovat',
      'Rename route': 'Přejmenovat trasu',
      'Rep {index}/{total}': 'Úsek {index}/{total}',
      'Resume': 'Obnovit',
      'Resumed unfinished workout ({km} km). Tap Resume.':
          'Nedokončený trénink obnoven ({km} km). Klepni na Obnovit.',
      'Ride': 'Cyklistika',
      'Route export {name} ({km} km) from RUNCYRA.':
          'Export trasy {name} ({km} km) z RUNCYRA.',
      'Route name': 'Název trasy',
      'Rowing': 'Veslování',
      'Run': 'Běh',
      'Running dynamics lab': 'Laboratoř dynamiky běhu',
      'SCREEN LOCKED': 'OBRAZOVKA ZAMČENA',
      'SPLITS (KM)': 'MEZIČASY (KM SPLITY)',
      'Save gear': 'Uložit vybavení',
      'Saved Routes & GPX': 'Uložené trasy & GPX',
      'Select Distance': 'Vyberte vzdálenost',
      'Select a route for live map navigation or upload your own GPX.':
          'Vyber trasu pro živou navigaci na mapě nebo nahraj vlastní GPX.',
      'Select a structured workout with automatic work and recovery countdown.':
          'Vyberte strukturovaný trénink s automatickým odpočtem úseků a meziklusů.',
      'Select active shoes or bike for recording':
          'Vybrat aktivní obuv nebo kolo pro záznam',
      'Select interval workout': 'Vybrat intervalový trénink',
      'Select saved route or import GPX':
          'Vybrat uloženou trasu nebo importovat GPX',
      'Set as default': 'Nastavit jako výchozí',
      'Share Live Beacon link': 'Sdílet odkaz Live Beacon',
      'Shoe model': 'Model obuvi',
      'Show map': 'Zobrazit mapu',
      'Skating': 'Bruslení',
      'Skiing': 'Lyžování',
      'Smart Hydration & Climate': 'Chytrá hydratace & klima',
      'Snowboarding': 'Snowboard',
      'Stay': 'Zůstat',
      'Stealing from rival +{area}': 'Zabíráš soupeři +{area}',
      'Stop Live Beacon': 'Zastavit Live Beacon',
      'Stops GPS recording and saves the workout to your journal ({km} km, {duration}).':
          'Ukončí se záznam GPS a trénink se uloží do vašeho deníku ({km} km, {duration}).',
      'Strategy Blueprint': 'Plán strategie',
      'Strength Training': 'Silový trénink',
      'Swim': 'Plavání',
      'Switch map to dark mode': 'Přepnout mapu na tmavý režim',
      'Switch map to light mode': 'Přepnout mapu na světlý režim',
      'Sync error': 'Chyba synchronizace',
      'Syncing location...': 'Synchronizuji polohu...',
      'TARGET PACE (PACER)': 'CÍLOVÉ TEMPO (PACER)',
      'TERRITORY STOLEN FROM RIVAL!': 'ÚZEMÍ UKRADENO SOUPEŘI!',
      'TIME': 'ČAS',
      'Tactical race plan': 'Taktický závodní plán',
      'Target Time': 'Cílový čas',
      'Target {pace}': 'Cíl {pace}',
      'To close: {m} m • ~{area}': 'Do uzavření: {m} m • ~{area}',
      'Track 400m tactics': 'Dráhový 400m taktik',
      'Trail Run': 'Trailový běh',
      'VOICE AI COACH': 'HLASOVÝ AI KOUČ',
      'Voice AI coach disabled': 'Hlasový AI kouč vypnut',
      'Voice AI coach enabled (splits & pace cues)':
          'Hlasový AI kouč zapnut (hlášení splitů & tempo)',
      'Voice AI coach off': 'Hlasový AI kouč vypnut',
      'Voice AI coach on': 'Hlasový AI kouč zapnut',
      'Walk': 'Chůze',
      'Warning, you are off the planned route!':
          'Pozor, jsi mimo naplánovanou trasu!',
      'Wind aero radar': 'Větrný aero radar',
      'Workout': 'Trénink',
      'Workout options': 'Možnosti tréninku',
      'Workout recording in progress': 'Probíhá záznam tréninku',
      'Yes, finish & save': 'Ano, dokončit a uložit',
      'Yoga': 'Jóga',
      'e.g. Canyon Aeroad CF': 'Např. Canyon Aeroad CF',
      'e.g. Nike Pegasus 41': 'Např. Nike Pegasus 41',
      '{count} splits': '{count} mezičasů',
      '{meters} m left in interval': 'Zbývá {meters} m do konce úseku',
      '{meters} meters remaining!': 'Zbývá {meters} metrů!',
      '{name} is cheering you on!': '{name} ti fandí!',
      '{name} saved and set for this workout':
          '{name} uloženo a nastaveno pro tento trénink',
      '{s}s ahead of target pace': 'O {s} s před cílovým tempem',
      '{s}s behind target pace': 'O {s} s za cílovým tempem',
    },
    'de': <String, String>{
      'World Athletics': 'Weltathletik',
      'Athletics': 'Athletik',
      'Main': 'Start',
      'Training': 'Training',
      'Nutrition': 'Ernahrung',
      'Game mode': 'Spielmodus',
      'Game Mode': 'Spielmodus',
      'Profile': 'Profil',
      'Settings': 'Einstellungen',
      'System language': 'App-Sprache',
      'Language': 'Sprache',
      'Choose the app language. The change applies immediately across the app.':
          'Wahle die App-Sprache. Die Anderung wird sofort in der gesamten App ubernommen.',
      'GENERAL': 'ALLGEMEIN',
      'ACCOUNT': 'KONTO',
      'CONNECTED APPS': 'VERBUNDENE APPS',
      'ABOUT': 'INFO',
      'Google Sign-In': 'Google-Anmeldung',
      'Sign in to restore data after reinstalling the app':
          'Melde dich an, um Daten nach einer Neuinstallation wiederherzustellen',
      'Add the AWS credentials to enable sign-in':
          'Fuge die AWS-Anmeldeinformationen hinzu, um die Anmeldung zu aktivieren',
      'Not set': 'Nicht eingerichtet',
      'Connected': 'Verbunden',
      'Disconnected': 'Getrennt',
      'AWS user ID: ': 'AWS-Benutzer-ID: ',
      'Sign in with Google': 'Mit Google anmelden',
      'Sign out': 'Abmelden',
      'Restore data': 'Daten wiederherstellen',
      'Backup Diagnostics': 'Backup-Diagnose',
      'Refreshing...': 'Aktualisiere...',
      'Refresh diagnostics': 'Diagnose aktualisieren',
      'Connect': 'Verbinden',
      'Disconnected from Strava': 'Strava wurde getrennt',
      'Failed to connect to Strava': 'Verbindung mit Strava fehlgeschlagen',
      'Sync your activities automatically':
          'Synchronisiere deine Aktivitaten automatisch',
      'Coach plánuje celý týden, ale po dokončených a odreviewovaných session umí přestavět i další dny.':
          'Der Coach plant die ganze Woche, kann nach abgeschlossenen und reviewten Einheiten aber auch die nachsten Tage neu aufbauen.',
      'Běh': 'Lauf',
      'Kolo': 'Rad',
      'Cyklo detail': 'Raddetail',
      'Cyklostezky': 'Radwege',
      'Export overlaye se nepovedl: \$e': 'Overlay-Export fehlgeschlagen: \$e',
      'Export souhrnu, trasy a splitů do PNG.':
          'Zusammenfassung, Route und Splits als PNG exportieren.',
      'Otevřít overlaye': 'Overlays offnen',
      'Počet sloupců': 'Spaltenanzahl',
      'Počítám hexy': 'Hexes werden berechnet',
      'Sdílení overlaye bylo zrušeno.':
          'Das Teilen des Overlays wurde abgebrochen.',
      'Sdílení overlaye se nepovedlo: \$e':
          'Teilen des Overlays fehlgeschlagen: \$e',
      'Sdílet': 'Teilen',
      'Sledovat mě': 'Mir folgen',
      'Statistiky mapy': 'Kartenstatistiken',
      'Stáhnout overlaye': 'Overlays herunterladen',
      'Světlý text': 'Heller Text',
      'Sync do kalendáře': 'Mit Kalender synchronisieren',
      'Turistické': 'Wandern',
      'Uložit PNG': 'PNG speichern',
      'Velikost písma': 'Schriftgrosse',
      'Vše': 'Alles',
      'Privacy Policy': 'Datenschutz',
      'Terms of Service': 'Nutzungsbedingungen',
      'Strava Authorization': 'Strava-Autorisierung',
      '1. Click "Authorize" in the Strava page that opened':
          '1. Klicke auf der geoffneten Strava-Seite auf "Authorize"',
      '2. Wait for redirect back to app':
          '2. Warte auf die Weiterleitung zur App',
      '3. Connection will complete automatically':
          '3. Die Verbindung wird automatisch abgeschlossen',
      'OK': 'OK',
      'Disconnect Strava?': 'Strava trennen?',
      'This will stop syncing activities from Strava. Your existing synced activities will remain in the app.':
          'Dadurch wird die Synchronisierung mit Strava beendet. Bereits synchronisierte Aktivitaten bleiben in der App.',
      'Cancel': 'Abbrechen',
      'Disconnect': 'Trennen',
      'Complete sign-in in the opened Google window.':
          'Schliesse die Anmeldung im geoffneten Google-Fenster ab.',
      'Sign out of Google account?': 'Vom Google-Konto abmelden?',
      'This will disconnect the Google account and cloud restore will not be available until you sign in again.':
          'Dadurch wird das Google-Konto getrennt und die Cloud-Wiederherstellung ist erst nach erneuter Anmeldung verfugbar.',
      'Google account disconnected.': 'Google-Konto wurde getrennt.',
      'Could not launch URL': 'URL konnte nicht geoffnet werden',
      'Strava': 'Strava',
      'Open Privacy Policy': 'Datenschutz offnen',
      'Open Terms of Service': 'Nutzungsbedingungen offnen',
      'Failed to load profile': 'Profil konnte nicht geladen werden',
      'AI Coach Chat': 'AI Coach Chat',
      'Coach Persona': 'Coach-Persona',
      'Listening...': 'Zuhören...',
      'Playing Coach Voice...': 'Coach-Stimme abspielen...',
      'Simulated Voice': 'Simulierte Stimme',
      'Data Nerd': 'Daten-Nerd',
      'Tough Love Sergeant': 'Schleifer',
      'Zen Master': 'Zen-Meister',
      'Cheerleader': 'Cheerleader',
      'CRITICAL': 'KRITISCH',
      'WARNING': 'WARNUNG',
      'Critical wear: Cushioning integrity is at \$percentage%. Consider replacing this shoe.':
          'Kritischer Verschleiß: Die Dämpfungsintegrität liegt bei \$percentage%. Erwägen Sie den Austausch dieses Schuhs.',
      'Shoe exceeded 500 km: \$distance km. Cushioning integrity is \$percentage%.':
          'Schuh hat 500 km überschritten: \$distance km. Die Dämpfungsintegrität beträgt \$percentage%.',
      'Low cushioning: Integrity is at \$percentage%. We recommend adding a new pair to rotation.':
          'Geringe Dämpfung: Integrität liegt bei \$percentage%. Wir empfehlen, ein neues Paar in die Rotation aufzunehmen.',
      '4x100m Relay Race': '4x100m-Staffellauf',
      'Start Relay Race': 'Staffellauf starten',
      'Submit Baton Pass': 'Stab übergeben',
      'Tap in the zone!': 'In der Zone tippen!',
      'Perfect Exchange!': 'Perfekte Übergabe!',
      'Good Exchange': 'Gute Übergabe',
      'Poor Exchange': 'Schlechte Übergabe',
      'Baton Dropped!': 'Stab fallen gelassen!',
      'Disqualified!': 'Disqualifiziert!',
      'Total Time': 'Gesamtzeit',
      'Place': 'Platz',
      'Time Saved': 'Eingesparte Zeit',
      'Dismiss': 'Schließen',
      'Rival Teams': 'Gegnerische Teams',
      'Leg': 'Wechsel',
      'Exchanges': 'Übergaben',
      'Baton pass minigame': 'Stabübergabe-Minispiel',
      'Rewards': 'Belohnungen',
      'Combined Events': 'Mehrkämpfe',
      'Decathlon': 'Zehnkampf',
      'Heptathlon': 'Siebenkampf',
      'Start Combined Event': 'Mehrkampf starten',
      'Rivals': 'Gegner',
      'Current Event': 'Aktuelle Disziplin',
      'Total Score': 'Gesamtpunktzahl',
      'Projected Score': 'Projizierte Punktzahl',
      'Standings': 'Platzierungen',
      'Diamond League': 'Diamond League',
      'Foul!': 'Fehlversuch!',
      'Perfect Attempt!': 'Perfekter Versuch!',
      'Good Attempt': 'Guter Versuch',
      'Poor Attempt': 'Schlechter Versuch',
      'Minigame Active': 'Minispiel aktiv',
      'Submit Attempt': 'Versuch senden',
      'Submit Performance': 'Leistung senden',
      'Training Zone Calibration': 'Trainingszonen-Kalibrierung',
      'Training Zone Calibration Center': 'Trainingszonen-Kalibrierungszentrum',
      'Auto-Adapt to Training Data': 'Automatische Anpassung an Trainingsdaten',
      'If enabled, zones are automatically updated based on your peak heart rate and paces from workouts.':
          'Wenn aktiviert, werden die Zonen basierend auf Ihrer maximalen Herzfrequenz und den Geschwindigkeiten aus den Trainingseinheiten automatisch aktualisiert.',
      'Manual Test Calculators': 'Manuelle Testrechner',
      'History Estimator': 'Verlaufsschätzer (30 Tage)',
      'Calculate Zones': 'Zonen berechnen',
      'Save & Apply': 'Speichern & Anwenden',
      'Cooper 12-Min Test': 'Cooper 12-Minuten-Test',
      'Karvonen HRR': 'Karvonen-Methode (HRR)',
      'LTHR (Joe Friel)': 'LTHR (Joe Friel Schwelle)',
      'FTP (Power)': 'FTP (Funktionelle Leistungsschwelle)',
      'Threshold Parameter': 'Schwellenwert-Parameter',
      'Enter the test result value below to calibrate your zones.':
          'Geben Sie den Testergebniswert unten ein, um Ihre Zonen zu kalibrieren.',
      'Current Zones': 'Aktuelle Zonen',
      'Calculated Zones': 'Berechnete Zonen',
      'Estimated from past 30 days': 'Geschätzt aus den letzten 30 Tagen',
      'The app analyzed your real training activity over the last 30 days and derived the following key parameters for your training zones.':
          'Die App hat Ihre reale Trainingsaktivität der letzten 30 Tage analysiert und die folgenden Schlüsselparameter für Ihre Trainingszonen abgeleitet.',
      'Do you want to apply these parameters and completely reconfigure your heart rate, pace and power zones based on real data?':
          'Möchten Sie diese Parameter anwenden und Ihre Herzfrequenz-, Pace- und Power-Zonen anhand realer Daten neu konfigurieren?',
      'Max Heart Rate (HRmax)': 'Maximale Herzfrequenz (HFmax)',
      'Resting Heart Rate (HRrest)': 'Ruhepuls (HFruhe)',
      'Lactate Threshold HR (LTHR)': 'Laktatschwelle (LTHR)',
      '12-Minute Distance': '12-Minuten-Distanz',
      'Functional Threshold Power (FTP)':
          'Funktionelle Schwellenleistung (FTP)',
      'Estimated Max HR': 'Geschätzte max. HF',
      'Estimated Resting HR': 'Geschätzter Ruhepuls',
      'Estimated LTHR': 'Geschätzte LTHR',
      'Recalibrate Now': 'Jetzt rekalibrieren',
      'Auto-Adaptive: Active': 'Auto-adaptiv: Aktiv',
      'Edit heart rate parameters': 'Herzfrequenz-Parameter bearbeiten',
      'Resting HR (bpm)': 'Ruhepuls (bpm)',
      'Edit Heart Rate Settings': 'Herzfrequenzeinstellungen bearbeiten',
      'Invalid values entered. Please check that Max HR and Resting HR are in standard ranges.':
          'Ungültige Werte eingegeben. Bitte überprüfen Sie die Bereiche.',
      'Card Theme': 'Kartendesign',
      'Classic': 'Klassisch',
      'Cyberpunk': 'Cyberpunk',
      'Dark Neon': 'Dunkles Neon',
      'Minimalist': 'Minimalistisch',
      'Shoe rotation stats': 'Schuhrotation-Statistiken',
      'Locker Rotation': 'Locker-Rotation',
      // Icon-only controls carry their label as a tooltip, and that tooltip
      // is what a screen reader announces. Without these entries every one
      // of them stays English.
      'Back': 'Zurück',
      'Forward': 'Vorwärts',
      'Help': 'Hilfe',
      'Send': 'Senden',
      'More information': 'Mehr Informationen',
      'Notifications': 'Benachrichtigungen',
      'Sound on': 'Ton an',
      'Pause': 'Pause',
      'Bluetooth': 'Bluetooth',
      'Enter fullscreen': 'Vollbild',
      'Exit fullscreen': 'Vollbild beenden',
      'Collapse': 'Einklappen',
      'Expand': 'Ausklappen',
      'Bookmark': 'Merken',
      'Favourite': 'Favorit',
      'Scan code': 'Code scannen',
      'Connection': 'Verbindung',
      'Spatial audio': 'Raumklang',
      'Sensors': 'Sensoren',
      'Insights': 'Auswertungen',
      'Lab': 'Labor',
      'Previous month': 'Vorheriger Monat',
      'Next month': 'Nächster Monat',
      'More options': 'Weitere Optionen',
      'Confirm': 'Bestätigen',
      'Previous': 'Zurück',
      'Next': 'Weiter',
      'Previous week': 'Vorherige Woche',
      'Next week': 'Nächste Woche',
      'Previous day': 'Vorheriger Tag',
      'Next day': 'Nächster Tag',
      'My location': 'Mein Standort',
      'Fantasy pick': 'Fantasy-Tipp',
      'Presets': 'Voreinstellungen',
      'Reset': 'Zurücksetzen',
      'Open': 'Öffnen',
      'Decrease': 'Verringern',
      'Increase': 'Erhöhen',
      'Add water': 'Wasser hinzufügen',
      // Bulk UI localisation pass.
      '2 LIVE': '2 LIVE',
      '30-Day Workload Trend': '30-Tage-Belastungstrend',
      '36h Carb Load Strategy': '36h-Carboloading-Strategie',
      '3D Campus World': '3D-Campuswelt',
      '3D Coach Core': '3D-Coach-Kern',
      '6 ads total today. The first one pays 50 XP, then five more pay 10 XP each.':
          'Insgesamt 6 Anzeigen heute. Die erste bringt 50 XP, fünf weitere je 10 XP.',
      '9:16 AI REEL / STORY STUDIO': '9:16 AI REEL-/STORY-STUDIO',
      'A coach week should be staged, not merely survived.':
          'Eine Trainerwoche will inszeniert werden, nicht bloß überstanden.',
      'A day arranged around leverage, not around empty hours.':
          'Ein Tag, der um Hebelwirkung herum gebaut ist, nicht um leere Stunden.',
      'A denser badge wall with cleaner category progress, faster scanning and a more collectible feel.':
          'Eine dichtere Abzeichenwand mit übersichtlicherem Kategoriefortschritt, schnellerem Erfassen und einem stärkeren Sammlergefühl.',
      'A live rival card appears as soon as the leaderboard has another athlete near your lane.':
          'Sobald in der Bestenliste ein anderer Athlet in der Nähe deiner Bahn steht, erscheint eine Live-Rivalenkarte.',
      'A premium progression system for PBs, calibrated by event type and current performance banding.':
          'Ein Premium-Progressionssystem für PBs, kalibriert nach Disziplintyp und aktuellem Leistungsband.',
      'A quick newsroom briefing on what dominates this feed right now, which source is carrying the most weight, and how much of it you already marked to revisit.':
          'Ein kurzes Newsroom-Briefing dazu, was diesen Feed gerade dominiert, welche Quelle das meiste Gewicht trägt und wie viel davon du schon zum Nachlesen markiert hast.',
      'A strong activity detail should not stop at interpretation. It should make the next smart action obvious.':
          'Ein starkes Aktivitätsdetail sollte nicht bei der Interpretation aufhören. Es sollte den nächsten klugen Schritt offensichtlich machen.',
      'A strong game hub should always make the next return visit feel obvious: one more session, one more meet, one more rival gap to close.':
          'Ein starker Game-Hub sollte den nächsten Besuch immer selbstverständlich wirken lassen: noch eine Einheit, noch ein Wettkampf, noch ein Rückstand auf einen Rivalen, den du schließen kannst.',
      'A strong plan is not just physiologically smart. It also survives real weeks, protects key sessions, and recovers quickly when things slip.':
          'Ein starker Plan ist nicht nur physiologisch klug. Er übersteht auch echte Wochen, schützt Schlüsseleinheiten und erholt sich schnell, wenn etwas schiefgeht.',
      'A stronger game loop should summarize what shifted while you were away instead of dropping you back into the academy cold.':
          'Eine stärkere Game-Loop sollte zusammenfassen, was sich in deiner Abwesenheit verändert hat, statt dich ohne Kontext zurück in die Akademie zu werfen.',
      'A tighter read on where the academy is pushing right now, from event identity to rank pressure.':
          'Ein schärferer Blick darauf, wohin die Akademie gerade drängt – von der Disziplin-Identität bis zum Ranglistendruck.',
      'ABORTOVAT': 'ABBRECHEN',
      'AI Fueling Coach': 'AI-Coach für Energiezufuhr',
      'AI Shoewise Route Planner': 'AI-Routenplaner Shoewise',
      'AI Supercompensation': 'AI-Superkompensator',
      'EXPONENTIAL\n(Scientific)': 'EXPONENTIELL\n(Wissenschaftlich)',
      'LINEAR\n(Classic)': 'LINEAR\n(Klassisch)',
      'STEP\n(Drop)': 'STUFE\n(Abrupt)',
      'DAYS UNTIL RACE': 'TAGE BIS ZUM RENNEN',
      'CURRENT FITNESS (CTL)': 'AKTUELLE FITNESS (CTL)',
      'CURRENT FATIGUE (ATL)': 'AKTUELLE ERMÜDUNG (ATL)',
      'PROJECTED FITNESS BIOMETRICS': 'PROJIZIERTE FITNESS-BIOMETRIE',
      'AI TAPERING RECOMMENDATIONS': 'AI-TAPERING-EMPFEHLUNGEN',
      'ANALYSIS AND RECOMMENDED PROTOCOL': 'ANALYSE UND EMPFOHLENES PROTOKOLL',
      'Reset to my actual data': 'Auf meine echten Daten zurücksetzen',
      'EXPONENTIAL TAPER': 'EXPONENTIELLER TAPER',
      'LINEAR TAPER': 'LINEARER TAPER',
      'STEP TAPER': 'STUFEN-TAPER',
      'ATHLETICS PB STORY': 'LEICHTATHLETIK-PB-STORY',
      'AUTONOMIC NERVOUS SYSTEM RECOVERY':
          'ERHOLUNG DES AUTONOMEN NERVENSYSTEMS',
      'Academy Vitals': 'Vitalwerte der Akademie',
      'Academy pulse': 'Puls der Akademie',
      'Accept Result': 'Ergebnis annehmen',
      'Acceptable Use': 'Zulässige Nutzung',
      'Acceptance of Terms': 'Zustimmung zu den Bedingungen',
      'Action Potential AP': 'Aktionspotenzial AP',
      'Action Steps': 'Handlungsschritte',
      'Active Co-op Challenges': 'Aktive Koop-Herausforderungen',
      'Active Source Layer': 'Aktive Quellenebene',
      'Active filters': 'Aktive Filter',
      'Activity Feed': 'Aktivitäten-Feed',
      'just now': 'gerade eben',
      'Friend': 'Freund',
      'Activity saved to training log':
          'Aktivität im Trainingstagebuch gespeichert',
      'Activity type': 'Aktivitätstyp',
      'Acute-to-Chronic Ratio': 'Verhältnis akuter zu chronischer Belastung',
      'Adaptation opportunities': 'Chancen zur Anpassung',
      'Adaptation scorecard': 'Anpassungsbilanz',
      'Add & Continue': 'Hinzufügen & fortfahren',
      'Add Equipment': 'Ausrüstung hinzufügen',
      'Add More Equipment': 'Weitere Ausrüstung hinzufügen',
      'Add Nutrition': 'Ernährung hinzufügen',
      'Add Record': 'Eintrag hinzufügen',
      'Add another discipline': 'Weitere Disziplin hinzufügen',
      'Add first record': 'Ersten Eintrag hinzufügen',
      'Add shoes, spikes, and bikes, then link them to activities so every kilometer is tracked automatically.':
          'Füge Schuhe, Spikes und Räder hinzu und verknüpfe sie mit Aktivitäten, damit jeder Kilometer automatisch erfasst wird.',
      'Add your own item to the database and library':
          'Füge dein eigenes Element zur Datenbank und Bibliothek hinzu',
      'Advanced Metrics': 'Erweiterte Metriken',
      'Advanced profile tools': 'Erweiterte Profil-Tools',
      'Anytime': 'Jederzeit',
      'App Focus Mode': 'App-Fokusmodus',
      'Apple Watch can flow in cleanly through Apple Health. Garmin and COROS can feed the same dashboard too when they sync into Apple Health or Health Connect.':
          'Die Apple Watch lässt sich sauber über Apple Health anbinden. Garmin und COROS können dasselbe Dashboard ebenfalls speisen, wenn sie sich mit Apple Health oder Health Connect synchronisieren.',
      'Apply a real plan correction here instead of opening a deeper lane first.':
          'Nimm hier eine echte Plankorrektur vor, statt zuerst eine tiefere Ebene zu öffnen.',
      'Apply the coach decision directly to the next unfinished workout instead of only reading advice.':
          'Wende die Coach-Entscheidung direkt auf das nächste offene Training an, statt den Rat nur zu lesen.',
      'Athlete Academy': 'Athleten-Akademie',
      'Athlete Watchlist': 'Athleten-Watchlist',
      'Athlete blueprint': 'Athleten-Blaupause',
      'Athletics Campus': 'Leichtathletik-Campus',
      'Athletics Leaderboard': 'Leichtathletik-Rangliste',
      'Athletics Newsroom': 'Leichtathletik-Newsroom',
      'Athletics Watchlist': 'Leichtathletik-Watchlist',
      'Automatically recalculated from your saved activities and current filters.':
          'Automatisch aus deinen gespeicherten Aktivitäten und den aktuellen Filtern neu berechnet.',
      'Autopilot cues': 'Autopilot-Hinweise',
      'Avg readiness': 'Durchschn. Bereitschaft',
      'BACK': 'ZURÜCK',
      'BANISTER IMPULSE-RESPONSE MODEL': 'BANISTER-IMPULS-ANTWORT-MODELL',
      'BENEFITS & PHYSIOLOGY': 'NUTZEN & PHYSIOLOGIE',
      'BIOENERGETICS MAP': 'BIOENERGETIK-KARTE',
      'BOTA A': 'SCHUH A',
      'BOTA B': 'BOTA B',
      'Back to world': 'Zurück zur Welt',
      'Barcode not found': 'Barcode nicht gefunden',
      'Basic Information': 'Grundinformationen',
      'Behavior goals': 'Verhaltensziele',
      'Benchmark gaps': 'Benchmark-Lücken',
      'Best next move': 'Bester nächster Schritt',
      'Block momentum': 'Block-Momentum',
      'Block narrative': 'Erzählung des Blocks',
      'Block roadmap': 'Blockfahrplan',
      'Bolest achilovky (Achilles Soreness)': 'Achillessehnenschmerzen',
      'Bolest kolene (Knee Strain)': 'Knieschmerzen',
      'Build your equipment locker': 'Bau dir dein Ausrüstungsfach auf',
      'Build your run and bike ladder': 'Bau dir deine Lauf- und Rad-Leiter',
      'Build your\\nnutrition system': 'Bau dein\\nErnährungssystem auf',
      'Built in RUNCYRA': 'Erstellt in RUNCYRA',
      'By accessing or using RUNCYRA ("the App"), you agree to be bound by these Terms of Service. If you do not agree to these terms, please do not use the App.':
          'Mit dem Zugriff auf RUNCYRA („die App“) oder deren Nutzung erklärst du dich mit diesen Nutzungsbedingungen einverstanden. Wenn du diesen Bedingungen nicht zustimmst, nutze die App bitte nicht.',
      'CARBOHYDRATE ABSORPTION & OSMOLARITA':
          'KOHLENHYDRATAUFNAHME & OSMOLARITÄT',
      'CARDIOVASCULAR DRIFT & AEROBIC EFFICIENCY':
          'KARDIOVASKULÄRER DRIFT & AEROBE EFFIZIENZ',
      'Cardiovascular Drift (PW:HR)': 'Kardiovaskuläre Drift (PW:HR)',
      'AEROBICALLY STABLE (EFFICIENT)': 'AEROB STABIL (EFFIZIENT)',
      'MILD CARDIOVASCULAR DRIFT': 'LEICHTE KARDIOVASKULÄRE DRIFT',
      'METABOLIC DECOUPLING (FATIGUE)': 'METABOLISCHE ENTKOPPLUNG (ERMÜDUNG)',
      'MEASURED HR DRIFT (BPM)': 'GEMESSENE HF-DRIFT (BPM)',
      'TEST HR DRIFT (BPM)': 'TEST-HF-DRIFT (BPM)',
      'Reset to measured value': 'Auf Messwert zurücksetzen',
      'BLOOD PLASMA': 'BLUTPLASMA',
      'GLYCOGEN RESERVE': 'GLYKOGENRESERVE',
      'CARDIAC STROKE VOLUME': 'SCHLAGVOLUMEN DES HERZENS',
      '3D HEART CHAMBER & CARDIOMATRIX': '3D-HERZKAMMER & KARDIOMATRIX',
      'Ventricular pulsation, systolic contraction & stress zones':
          'Ventrikelpulsation, systolische Kontraktion & Belastungszonen',
      'SHOW 3D': '3D ANZEIGEN',
      'HIDE 3D': '3D AUSBLENDEN',
      'Tactical Race Plan': 'Taktischer Rennplan',
      'AVERAGE PACE': 'DURCHSCHNITTLICHE PACE',
      'START RACE WITH THIS PACER': 'RENNEN MIT DIESEM PACER STARTEN',
      'ENERGY MATRIX & GLYCOGEN': 'ENERGIEMATRIX & GLYKOGEN',
      'WATCH THE WALL': 'VORSICHT VOR DER WAND',
      'STABLE FUEL': 'STABILER TREIBSTOFF',
      'Calories burned': 'Verbrannte Kalorien',
      'Carbohydrates': 'Kohlenhydrate',
      'Hourly expenditure': 'Stündlicher Verbrauch',
      'Fluid loss': 'Flüssigkeitsverlust',
      'Swipe finger across the graph to inspect route kilometers':
          'Wischen Sie über das Diagramm, um die Streckenkilometer zu untersuchen',
      'CHALLENGES': 'HERAUSFORDERUNGEN',
      'CHRONO-THERMAL CONTRAST': 'CHRONO-THERMISCHER KONTRAST',
      'Chronic Load & TSB': 'Chronische Belastung & TSB',
      'The ratio between long-term fitness (CTL), short-term fatigue (ATL) and form (TSB). Calculated from your logged workouts, not from an idealized model.':
          'Das Verhältnis zwischen langfristiger Fitness (CTL), kurzfristiger Ermüdung (ATL) und Form (TSB). Berechnet aus deinen protokollierten Workouts, nicht aus einem Modell.',
      'Failed to load data': 'Daten konnten nicht geladen werden',
      'NOTHING TO MODEL YET': 'NOCH NICHTS ZU MODELLIEREN',
      'THE CURVE IS STILL ACCUMULATING': 'DIE KURVE LÄDT NOCH',
      'CTL (FITNESS) vs. ATL (FATIGUE) CURVES':
          'CTL (FITNESS) vs. ATL (ERMÜDUNG) KURVEN',
      'PLANNED TOMORROW SESSION (TSS)': 'GEPLANTES MORGIGES TRAINING (TSS)',
      'FITNESS (CTL)': 'FITNESS (CTL)',
      'FATIGUE (ATL)': 'ERMÜDUNG (ATL)',
      'FORM (TSB BALANCE)': 'FORM (TSB-BALANCE)',
      'ACWR RATIO (GABBETT)': 'ACWR-VERHÄLTNIS (GABBETT)',
      'CLAIM REWARD': 'BELOHNUNG ABHOLEN',
      'COACH NOTES': 'TRAINERNOTIZEN',
      'Calendar Overview': 'Kalenderübersicht',
      'Camera': 'Kamera',
      'Campaign systems, district lore, vendor archives, museum records and live chronicle layers for the athletics campus.':
          'Kampagnensysteme, Bezirksgeschichten, Händlerarchive, Museumsaufzeichnungen und lebendige Chronik-Ebenen für den Leichtathletik-Campus.',
      'Career Mode': 'Karrieremodus',
      'Catch when synced physiology and lived reality stop telling the same story.':
          'Erkenne, wenn synchronisierte Physiologie und gelebte Realität nicht mehr dieselbe Geschichte erzählen.',
      'Catch where the plan is drifting away from real proof.':
          'Erkenne, wo der Plan sich von echten Belegen entfernt.',
      'Change Photo': 'Foto ändern',
      'Change route': 'Route ändern',
      'Changes to Terms': 'Änderungen der Bedingungen',
      'Changes to This Policy': 'Änderungen dieser Richtlinie',
      'Checklist': 'Checkliste',
      'Choose Photo Source': 'Fotoquelle wählen',
      'Choose a Badge': 'Abzeichen Wählen',
      'Choose the cleanest way to add the next training signal so this screen keeps feeling like forward momentum.':
          'Wähle den saubersten Weg, das nächste Trainingssignal hinzuzufügen, damit dieser Screen sich weiterhin nach Vorwärtsbewegung anfühlt.',
      'Circadian Optimizer': 'Zirkadianer Optimierer',
      'Clear all': 'Alle löschen',
      'Clear filters': 'Filter zurücksetzen',
      'Clear this showcase slot': 'Diesen Vitrinen-Slot leeren',
      'Closed athletics world': 'Geschlossene Leichtathletik-Welt',
      'Club Season': 'Vereinssaison',
      'Club and community should feel like a real operating layer: who is carrying momentum, which team challenges are live, and what proof the group can point to right now.':
          'Club und Community sollen sich wie eine echte Betriebsebene anfühlen: wer gerade Schwung hat, welche Team-Challenges laufen und welche Belege die Gruppe jetzt vorweisen kann.',
      'Coach Consultation': 'Trainer-Beratung',
      'Coach Week': 'Coach-Woche',
      'Coach checkpoints': 'Coach-Checkpoints',
      'Coach contradiction check': 'Widerspruchsprüfung des Coaches',
      'Coach debrief': 'Coach-Nachbesprechung',
      'Coach decision digest': 'Zusammenfassung der Trainerentscheidungen',
      'Coach horizon execution': 'Umsetzung des Coach-Horizonts',
      'Coach lessons': 'Lektionen vom Coach',
      'Coach notes': 'Trainernotizen',
      'Coach operating mode': 'Coach-Betriebsmodus',
      'Coach precision is only as strong as the signals feeding it. This audit shows what the engine can trust and what is still blurring decisions.':
          'Die Präzision des Coaches ist nur so gut wie die Signale, die ihn speisen. Dieses Audit zeigt, worauf die Engine vertrauen kann und was Entscheidungen noch verwischt.',
      'Coach quick commands': 'Schnellbefehle des Coachs',
      'Coach shortcuts': 'Coach-Shortcuts',
      'Coach signal': 'Coach-Signal',
      'Coach snapshot': 'Coach-Überblick',
      'Coach transparency': 'Coach-Transparenz',
      'Coach trust summary': 'Zusammenfassung des Coach-Vertrauens',
      'Coach week': 'Coach-Woche',
      'Coach week outlook': 'Coach-Wochenausblick',
      'Complete rest. Keep the day psychologically easy too.':
          'Vollständige Ruhe. Halte den Tag auch mental leicht.',
      'Complete workouts to earn XP, then invest it in Game Mode.':
          'Absolviere Workouts, um XP zu verdienen, und investiere sie dann im Game Mode.',
      'Complete your onboarding setup or pair Strava in settings to generate your daily plan.':
          'Schließe die Ersteinrichtung ab oder verbinde Strava in den Einstellungen, damit dein Tagesplan erstellt werden kann.',
      'Compliance forecast': 'Prognose der Planeinhaltung',
      'Confidence': 'Konfidenz',
      'Confidence Decay Radar': 'Radar für Konfidenzverfall',
      'Confidence pulse': 'Vertrauens-Puls',
      'Connect heart rate, pace, or power streams to unlock this view.':
          'Verbinde Herzfrequenz-, Tempo- oder Leistungsdaten, um diese Ansicht freizuschalten.',
      'Connected data': 'Verbundene Daten',
      'Consistency economics': 'Ökonomie der Konstanz',
      'Consistency rescue': 'Konstanz-Rettung',
      'Contact Us': 'Kontaktiere uns',
      'Continue Season': 'Saison fortsetzen',
      'Contribute Work': 'Arbeit beitragen',
      'Control tower': 'Kontrollturm',
      'Cost of aggression': 'Preis der Aggressivität',
      'Create a new ladder and start tracking what unlocks each next tier.':
          'Erstelle eine neue Leiter und verfolge, was die jeweils nächste Stufe freischaltet.',
      'Current coach horizon': 'Aktueller Coach-Horizont',
      'Current tier progress': 'Fortschritt in der aktuellen Stufe',
      'Cycle Command Center': 'Zyklus-Kommandozentrale',
      'Cycle awareness should change the plan, not just the calendar.':
          'Zykluswissen sollte den Plan verändern, nicht nur den Kalender.',
      'Cycle structure': 'Zyklusstruktur',
      'DAILY CORE': 'TÄGLICHER KERN',
      'DECISION SUPPORT ENGINE': 'ENGINE FÜR ENTSCHEIDUNGSUNTERSTÜTZUNG',
      'DECOUPLING HR vs. PACE CURVE': 'ENTKOPPLUNG: KURVE HF vs. TEMPO',
      'DECOUPLING INDEX (PW:HR)': 'ENTKOPPLUNGSINDEX (PW:HR)',
      'DEMO': 'DEMO',
      'DNA Bio-Hacking Portal': 'DNA-Biohacking-Portal',
      'DRIFT SINCE YESTERDAY': 'ABWEICHUNG SEIT GESTERN',
      'Daily Core': 'Tägliche Basis',
      'Daily Duel': 'Tägliches Duell',
      'Daily Recovery Cockpit': 'Regenerations-Übersicht',
      'Daily and weekly challenges should feel like a live mission board, not a passive checklist. This is where return pressure stays visible between meets.':
          'Tages- und Wochen-Challenges sollen sich wie ein lebendiges Missionsboard anfühlen, nicht wie eine passive Checkliste. Hier bleibt der Rückkehrdruck zwischen den Wettkämpfen sichtbar.',
      'Daily coach call': 'Tägliche Coach-Entscheidung',
      'Daily protocols & timing': 'Tagesprotokolle & Timing',
      'Daily recovery cockpit': 'Regenerations-Übersicht',
      'Data Storage and Security': 'Datenspeicherung und Sicherheit',
      'Data and Accuracy': 'Daten und Genauigkeit',
      'Data quality audit': 'Datenqualitäts-Audit',
      'Date': 'Datum',
      'Day Planner': 'Tagesplaner',
      'Day card sharing was dismissed.':
          'Das Teilen der Tageskarte wurde abgebrochen.',
      'Day mission': 'Tagesmission',
      'Decide how much of the stack really needs to be rebuilt after a trigger fires.':
          'Entscheide, wie viel vom Stack nach dem Auslösen eines Triggers wirklich neu gebaut werden muss.',
      'Decision Drift Guard': 'Wächter für Entscheidungsdrift',
      'Decision Replay': 'Entscheidungs-Replay',
      'Decision debt': 'Entscheidungsschuld',
      'Decision windows': 'Entscheidungsfenster',
      'Default': 'Standard',
      'Degraded Runtime Reached': 'Eingeschränkte Laufzeit erreicht',
      'Delete Record': 'Eintrag löschen',
      'Delete Session': 'Einheit löschen',
      'Description': 'Beschreibung',
      'Description of Service': 'Beschreibung des Dienstes',
      'Development Tracks': 'Entwicklungspfade',
      'Discard': 'Verwerfen',
      'Discard recording?': 'Aufzeichnung verwerfen?',
      'Disciplines': 'Disziplinen',
      'Distribution': 'Verteilung',
      'Drag to simulate a training stress score (TSS) and see how it impacts your future fatigue and form.':
          'Zieh, um einen Training Stress Score (TSS) zu simulieren, und sieh, wie er deine künftige Ermüdung und Form beeinflusst.',
      'Durability watch': 'Haltbarkeitsüberwachung',
      'ELITE TIMING ARCHITECTURE': 'ELITE-TIMING-ARCHITEKTUR',
      'ENTER RACE': 'RENNEN BETRETEN',
      'EVENT SCHEDULE': 'WETTKAMPFPLAN',
      'EXPORT TO REELS / STORIES': 'IN REELS / STORIES EXPORTIEREN',
      'Each card should answer one question fast: is this venue worth another check, and why now?':
          'Jede Karte sollte eine Frage schnell beantworten: Ist dieser Ort einen weiteren Blick wert, und warum gerade jetzt?',
      'Each phase has a job, and most wasted weeks come from drifting away from that job without noticing.':
          'Jede Phase hat eine Aufgabe, und die meisten verschwendeten Wochen entstehen, weil man unbemerkt davon abdriftet.',
      'Edit Equipment': 'Ausrüstung bearbeiten',
      'Edit Name': 'Namen bearbeiten',
      'Educational content only. For medical conditions, eating disorders, or persistent symptoms (fatigue, injuries, GI issues), involve a qualified clinician or sports dietitian.':
          'Nur zu Bildungszwecken. Bei Erkrankungen, Essstörungen oder anhaltenden Symptomen (Müdigkeit, Verletzungen, Magen-Darm-Beschwerden) wende dich an eine qualifizierte Ärztin, einen qualifizierten Arzt oder eine Sporternährungsfachkraft.',
      'Elevation': 'Höhenmeter',
      'Elevation Profile': 'Höhenprofil',
      'Enter Stadium': 'Stadion betreten',
      'Enter the virtual world': 'Betritt die virtuelle Welt',
      'Enter world': 'Welt betreten',
      'Equipment Intelligence': 'Ausrüstungsanalyse',
      'Equipment Performance Hub': 'Ausrüstungs-Performance-Hub',
      'Equipment intelligence is right below in this profile flow.':
          'Die Ausrüstungs-Analyse findest du direkt darunter in diesem Profil.',
      'Evening': 'Abend',
      'Event proximity pressure': 'Druck durch den nahenden Wettkampf',
      'Event spotlight': 'Disziplin im Rampenlicht',
      'Every category now includes scanning, database search, favorites, recent history, library quick-adds and full recipe creation.':
          'Jede Kategorie umfasst jetzt Scannen, Datenbanksuche, Favoriten, den bisherigen Verlauf, Schnellzugriffe aus der Bibliothek und die vollständige Rezepterstellung.',
      'Every linked run and ride now feeds mileage directly into your shoes and bikes.':
          'Jeder verknüpfte Lauf und jede Fahrt schreibt die Kilometer jetzt direkt deinen Schuhen und Rädern gut.',
      'Evidence Sufficiency Gate': 'Schwelle für ausreichende Evidenz',
      'Execution checkpoints': 'Umsetzungs-Checkpoints',
      'Execution robustness': 'Robustheit der Umsetzung',
      'Execution simplicity': 'Einfachheit der Umsetzung',
      'Explore Network Map': 'Netzwerkkarte Erkunden',
      'Explore insights, game and labs by switching app modes below.':
          'Wechsle unten den App-Modus, um Insights, Spiel und Labs zu erkunden.',
      'Explore the interconnectivity of all 112+ modules, training logs, biological signals, and game elements in an interactive 2D orbital network.':
          'Erkunde die Vernetzung aller 112+ Module, Trainingsprotokolle, biologischen Signale und Spielelemente in einem interaktiven 2D-Orbitalnetzwerk.',
      'Export the current coach horizon to calendar to unlock execution scoring, post-workout reviews, and debrief quality.':
          'Exportiere den aktuellen Coach-Horizont in den Kalender, um Ausführungsbewertung, Nachbesprechungen nach dem Training und Debrief-Qualität freizuschalten.',
      'FLOW SPECTROGRAM': 'FLOW-SPEKTROGRAMM',
      'F_max (Sarcomere)': 'F_max (Sarkomer)',
      'Failure mode radar': 'Radar für Fehlerbilder',
      'Fallback options': 'Ausweichoptionen',
      'Fantasy board is full. Remove one ticket before adding another.':
          'Das Fantasy-Board ist voll. Entferne ein Ticket, bevor du ein weiteres hinzufügst.',
      'Fetching nutrition data...': 'Ernährungsdaten werden geladen...',
      'Filter lane': 'Filterleiste',
      'First-week dashboard focus': 'Dashboard-Fokus in der ersten Woche',
      'Focus ladder': 'Fokus-Leiter',
      'Followed athletes should create quick reasons to return. This rail surfaces the strongest and freshest signals from the names you already care about.':
          'Gefolgte Athleten sollen dir schnelle Gründe geben, zurückzukommen. Diese Leiste zeigt die stärksten und frischesten Signale von den Namen, die dir wichtig sind.',
      'Forge mission': 'Mission schmieden',
      'Forged a new shared mission for this week.':
          'Eine neue gemeinsame Mission für diese Woche wurde geschmiedet.',
      'Free XP at a glance': 'Gratis-XP auf einen Blick',
      'Freshness budget': 'Frische-Budget',
      'Freshness is a resource. The coach should show where it needs to be protected and where it is most likely to leak away.':
          'Frische ist eine Ressource. Der Coach soll zeigen, wo sie geschützt werden muss und wo sie am ehesten verloren geht.',
      'Friction map': 'Reibungskarte',
      'Fuel Command Brief': 'Einsatzbriefing Ernährung',
      'Fuel that explains performance, not just calories.':
          'Treibstoff, der Leistung erklärt – nicht nur Kalorien.',
      'Fueling intervention': 'Verpflegungsmaßnahme',
      'Functional Age': 'Funktionelles Alter',
      'GAMEDAY PROTOCOL': 'WETTKAMPFTAG-PROTOKOLL',
      'GAP Slope Pacing': 'GAP Steigungs-Pacing',
      '3D ELEVATION GAP PACE SIMULATOR': '3D-HÖHEN-GAP-PACE-SIMULATOR',
      '3D ELEVATION PROFILE TRAJECTORY': '3D-TRAJEKTORIE DES HÖHENPROFILS',
      'GRADE AND PACE CONTROL': 'STEIGUNGS- UND TEMPOSTEUERUNG',
      'Incline / Decline (%)': 'Steigung / Gefälle (%)',
      'Target flat road pace': 'Ziel-Flachpace',
      'Equivalent GAP Pace': 'Äquivalente GAP-Pace',
      'Pace after grade correction': 'Pace nach Steigungskorrektur',
      'Metabolic Cost': 'Metabolische Kosten',
      'Relative to flat': 'Verglichen mit der Ebene',
      'ELEVATION RUNNING AI GUIDE': 'AI-BIOMECHANIK-LEITFADEN FÜR BERGLÄUFE',
      'GLITCH BOSS DETEKCE': 'GLITCH-BOSS-ERKENNUNG',
      'Gallery': 'Galerie',
      'Game upgrades now show up alongside workouts and badges.':
          'Spiel-Upgrades erscheinen jetzt neben Workouts und Abzeichen.',
      'Gear': 'Ausrüstung',
      'Global Standings': 'Globale Rangliste',
      'Glucose command': 'Glukose-Steuerung',
      'Goal pressure alignment': 'Zieldruck-Abgleich',
      'Golden first reward': 'Goldene erste Belohnung',
      'Google sign-in could not be completed.':
          'Die Anmeldung mit Google konnte nicht abgeschlossen werden.',
      'Governing Law': 'Anwendbares Recht',
      'Guardrails': 'Leitplanken',
      'Gut Training Protocol': 'Darmtrainings-Protokoll',
      'HEAT': 'VORLAUF',
      'HRV Biofeedback Coach': 'HRV-Biofeedback-Coach',
      'Healthspan-inspired estimate using the data currently available in the app, not a medical or vendor-authenticated age model.':
          'Eine an Healthspan angelehnte Schätzung auf Basis der aktuell in der App verfügbaren Daten, kein medizinisches oder herstellerzertifiziertes Altersmodell.',
      'Hours': 'Stunden',
      'How We Use Your Information': 'Wie Wir Deine Daten Verwenden',
      'How the recovery score is being built from the health-store data today.':
          'Wie der Recovery-Score heute aus den Daten des Health-Stores aufgebaut wird.',
      'INSIGHTS & COACHING': 'ERKENNTNISSE & COACHING',
      'Identity, recovery, and performance are grouped here first so the profile reads like a dashboard instead of a long archive.':
          'Identität, Regeneration und Leistung stehen hier zuerst zusammen, damit sich das Profil wie ein Dashboard liest und nicht wie ein langes Archiv.',
      'If the day does not feel the way the plan expected, these are the next safest decisions.':
          'Wenn sich der Tag nicht so anfühlt, wie der Plan es erwartet hat, sind das die sichersten nächsten Entscheidungen.',
      'If you have any questions about these Terms of Service, please contact us through the app or email us at support@runcyra.com.':
          'Wenn du Fragen zu diesen Nutzungsbedingungen hast, kontaktiere uns über die App oder schreib uns an support@runcyra.com.',
      'If you have any questions about this Privacy Policy, please contact us through the app or email us at support@runcyra.com.':
          'Wenn du Fragen zu dieser Datenschutzerklärung hast, kontaktiere uns bitte über die App oder per E-Mail an support@runcyra.com.',
      'If-then rules': 'Wenn-dann-Regeln',
      'Illness flag': 'Krankheitsmarker',
      'Impact Lab': 'Wirkungslabor',
      'Import Activities': 'Aktivitäten importieren',
      'Improve': 'Verbessern',
      'Information We Collect': 'Daten, die wir erheben',
      'Injury-sensitive mode': 'Verletzungssensibler Modus',
      'Intake Recommendation': 'Empfohlene Zufuhr',
      'Intellectual Property': 'Geistiges Eigentum',
      'Intensity distribution': 'Intensitätsverteilung',
      'Intensity ladder': 'Intensitäts-Leiter',
      'Introduction': 'Einführung',
      'Keep': 'Behalten',
      'Keep Building': 'Weiterbauen',
      'Key Concepts': 'Schlüsselkonzepte',
      'Key session map': 'Karte der Schlüsseleinheiten',
      'Know whether there is enough evidence to act, not just enough confidence to sound smart.':
          'Erkenne, ob die Belege reichen, um zu handeln – nicht nur die Selbstsicherheit, um klug zu klingen.',
      'LANE': 'BAHN',
      'LEVEL UP': 'LEVEL-AUFSTIEG',
      'LIVE HEATMAP': 'LIVE-HEATMAP',
      'Lanes & Signals': 'Bahnen & Signale',
      'Last updated: April 2026': 'Zuletzt aktualisiert: April 2026',
      'Launch': 'Starten',
      'Launch Selected Zone': 'Ausgewählte Zone starten',
      'Let proven wins tilt the next recommendation before theory does.':
          'Lass bewährte Erfolge die nächste Empfehlung stärker beeinflussen als die Theorie.',
      'Level A Supplement Library': 'Supplement-Bibliothek Level A',
      'Limitation of Liability': 'Haftungsbeschränkung',
      'Live Audio Coach': 'Live-Audio-Coach',
      'Live Campus Feed': 'Live-Campus-Feed',
      'Load Diagnostics': 'Belastungsdiagnostik',
      'Load distribution': 'Belastungsverteilung',
      'Load honesty': 'Ehrlichkeit der Belastung',
      'Location permissions are denied.':
          'Standortberechtigungen sind verweigert.',
      'Location permissions are permanently denied.':
          'Der Standortzugriff ist dauerhaft verweigert.',
      'Location services are disabled.': 'Ortungsdienste sind deaktiviert.',
      'Log': 'Eintragen',
      'Log Activity': 'Aktivität erfassen',
      'Log what actually happened so the coach can judge execution quality and adapt the next week more intelligently.':
          'Trage ein, was wirklich passiert ist, damit der Coach die Ausführungsqualität bewerten und die nächste Woche klüger anpassen kann.',
      'Longest': 'Längste',
      'MICROLEARNING': 'MICROLEARNING',
      'MULTI-SOURCE SENSOR FUSION ENGINE':
          'SENSORFUSIONS-ENGINE FÜR MEHRERE QUELLEN',
      'Macro Balance': 'Makro-Balance',
      'Main contributors': 'Hauptfaktoren',
      'Manual': 'Manuell',
      'Map Conquest': 'Karteneroberung',
      'Map conquest contribution': 'Beitrag zur Karteneroberung',
      'Map conquest season': 'Karten-Eroberungssaison',
      'Map the exact events that should invalidate the current recommendation next.':
          'Bestimme genau die Ereignisse, die als Nächstes die aktuelle Empfehlung ungültig machen sollen.',
      'Meet Calendar': 'Wettkampfkalender',
      'Meet Radar': 'Wettkampf-Radar',
      'Meet Radar turns raw leaderboard rows into a quick venue briefing so the athletics tab feels alive, recent, and worth reopening.':
          'Meet Radar verwandelt rohe Bestenlisten-Zeilen in ein kurzes Venue-Briefing, damit sich der Leichtathletik-Tab lebendig, aktuell und wieder öffnenswert anfühlt.',
      'Micro-cycle verdict': 'Mikrozyklus-Urteil',
      'Micronutrient Optimization': 'Mikronährstoff-Optimierung',
      'Mileage, usage frequency, and sport split are calculated from your linked activities.':
          'Laufleistung, Nutzungshäufigkeit und Sportverteilung werden aus deinen verknüpften Aktivitäten berechnet.',
      'Minimum effective week': 'Minimal wirksame Woche',
      'Minutes': 'Minuten',
      'Mission Board': 'Missionsboard',
      'Mission Pressure': 'Missionsdruck',
      'Momentum board': 'Momentum-Board',
      'Morning': 'Morgen',
      'Multiplayer Readiness': 'Multiplayer-Bereitschaft',
      'News Watchlist': 'News-Watchlist',
      'Next best actions': 'Nächste beste Schritte',
      'Next check': 'Nächste Prüfung',
      'Next move': 'Nächster Schritt',
      'Nic': 'Nic',
      'No Free XP claim yet today. Your first reward will appear here as a glowing bar and in the feed below.':
          'Heute noch kein Gratis-XP abgeholt. Deine erste Belohnung erscheint hier als leuchtender Balken und im Feed darunter.',
      'No activities yet.': 'Noch keine Aktivitäten.',
      'No activity stream available yet':
          'Noch kein Aktivitäts-Stream verfügbar',
      'No articles match the current filters.':
          'Keine Artikel entsprechen den aktuellen Filtern.',
      'No data found for these filters.':
          'Für diese Filter wurden keine Daten gefunden.',
      'No equipment': 'Keine Ausrüstung',
      'No fantasy tickets drafted yet. Start with one leader and one watchlist-backed athlete so the board has both safety and tension.':
          'Noch keine Fantasy-Tickets gedraftet. Starte mit einem Leader und einem Athleten von deiner Watchlist, damit das Board Sicherheit und Spannung hat.',
      'No hard work planned today. Keep movement easy and let recovery do the real work.':
          'Heute steht keine harte Arbeit an. Halte die Bewegung locker und lass die Regeneration die eigentliche Arbeit machen.',
      'No linked activities yet. Once you select this equipment in workouts, kilometers will start accumulating here automatically.':
          'Noch keine verknüpften Aktivitäten. Sobald du diese Ausrüstung im Training auswählst, sammeln sich die Kilometer hier automatisch an.',
      'No live leaderboard payload yet':
          'Noch keine Live-Daten für die Rangliste',
      'No meets matching filters found.':
          'Keine Wettkämpfe gefunden, die den Filtern entsprechen.',
      'No multiplayer rows yet': 'Noch keine Multiplayer-Einträge',
      'No result yet': 'Noch kein Ergebnis',
      'No rivals yet — complete your first meet.':
          'Noch keine Rivalen — absolviere deinen ersten Wettkampf.',
      'No route found in the imported file':
          'In der importierten Datei wurde keine Route gefunden',
      'No saved watchlist yet': 'Noch keine gespeicherte Watchlist',
      'No sessions': 'Keine Einheiten',
      'No supplements logged for today':
          'Für heute sind keine Supplemente eingetragen',
      'No upcoming planned workout is available to update.':
          'Es ist kein bevorstehendes geplantes Training zum Aktualisieren verfügbar.',
      'No zone data available': 'Keine Zonendaten verfügbar',
      'Not enough valid running data yet': 'Noch nicht genug gültige Laufdaten',
      'Numbers to Remember': 'Zahlen zum Merken',
      'Nutrition Command Center': 'Ernährungs-Dashboard',
      'Nutrition Dashboard': 'Ernährungs-Dashboard',
      'Nutrition Tools': 'Ernährungs-Tools',
      'Calculators, meal targets, and nutrition insights':
          'Rechner, Mahlzeitenziele und Ernährungseinblicke',
      'Performance Nutrition Guide': 'Leitfaden für Sporternährung',
      'Performance Dark Theme': 'Dunkles Leistungsdesign',
      'Standard Dark Theme': 'Standard-Dunkeldesign',
      'Daily Fueling & Hydration': 'Tägliche Ernährung & Hydratation',
      'Glucose & Glycemic Response': 'Glukose & glykämische Reaktion',
      'Glycemic Response & Stability': 'Glykämische Reaktion & Stabilität',
      'Nutrition saved and added to Library!':
          'Ernährung gespeichert und zur Bibliothek hinzugefügt!',
      'Obnovit': 'Aktualisieren',
      'Official first': 'Offizielle zuerst',
      'One enclosed campus with a visible outer ring, active interior zones and seamless transitions.':
          'Ein geschlossener Campus mit sichtbarem Außenring, aktiven Innenzonen und nahtlosen Übergängen.',
      'One month view for training, streak continuity, and support signals in the same rhythm.':
          'Eine Monatsansicht für Training, Serienkontinuität und Unterstützungssignale im selben Rhythmus.',
      'Open Athletics': 'Leichtathletik öffnen',
      'Open Event Hub': 'Event-Hub öffnen',
      'Open Game': 'Spiel öffnen',
      'Open Info': 'Info öffnen',
      'Open Lab': 'Labor öffnen',
      'Open Meet Radar': 'Meeting-Radar öffnen',
      'Open Newsroom': 'Newsroom öffnen',
      'Open Rivals': 'Rivalen öffnen',
      'Open academy': 'Akademie öffnen',
      'Open action window': 'Aktionsfenster öffnen',
      'Open adaptive alert routing': 'Adaptives Alarm-Routing öffnen',
      'Open adaptive alerts': 'Adaptive Warnungen öffnen',
      'Open adaptive setup': 'Adaptives Setup öffnen',
      'Open add meal': 'Mahlzeit hinzufügen öffnen',
      'Open athlete': 'Athlet öffnen',
      'Open athletics': 'Leichtathletik öffnen',
      'Open autopilot day': 'Autopilot-Tag öffnen',
      'Open barcode': 'Barcode öffnen',
      'Open calendar': 'Kalender öffnen',
      'Open challenge forge': 'Challenge-Schmiede öffnen',
      'Open challenges': 'Herausforderungen öffnen',
      'Open coach ops': 'Coach-Ops öffnen',
      'Open coach week': 'Trainerwoche öffnen',
      'Open commerce command': 'Handelszentrale öffnen',
      'Open completion loop': 'Abschlussschleife öffnen',
      'Open confidence decay radar': 'Radar für Vertrauensverfall öffnen',
      'Open confidence envelope': 'Konfidenzband öffnen',
      'Open confidence preservation': 'Konfidenzerhaltung öffnen',
      'Open confidence recovery ETA':
          'ETA der Vertrauenswiederherstellung öffnen',
      'Open conquest map': 'Eroberungskarte öffnen',
      'Open cookbook': 'Kochbuch öffnen',
      'Open counterfactual coach': 'Kontrafaktischen Coach öffnen',
      'Open creator mode': 'Creator-Modus öffnen',
      'Open data truth': 'Datenwahrheit öffnen',
      'Open day planner': 'Tagesplaner öffnen',
      'Open decision drift guard': 'Entscheidungsdrift-Wächter öffnen',
      'Open decision replay': 'Entscheidungs-Replay öffnen',
      'Open decision validity horizon':
          'Gültigkeitshorizont der Entscheidung öffnen',
      'Open evidence sufficiency': 'Aussagekraft der Belege öffnen',
      'Open execution dose': 'Ausführungsdosis öffnen',
      'Open experiment sprint': 'Experiment-Sprint öffnen',
      'Open fallback mode': 'Fallback-Modus öffnen',
      'Open fantasy': 'Fantasy öffnen',
      'Open full readout': 'Vollständige Auswertung öffnen',
      'Open game': 'Spiel öffnen',
      'Open game world': 'Spielwelt öffnen',
      'Open health vault': 'Gesundheitstresor öffnen',
      'Open intake calculator': 'Zufuhr-Rechner öffnen',
      'Open intervention impact': 'Interventionswirkung öffnen',
      'Open intervention memory': 'Interventionsgedächtnis öffnen',
      'Open intervention queue': 'Interventions-Warteschlange öffnen',
      'Open journey': 'Reise öffnen',
      'Open leaderboard': 'Bestenliste öffnen',
      'Open module': 'Modul öffnen',
      'Open news watchlist': 'Nachrichten-Watchlist öffnen',
      'Open newsroom': 'Newsroom öffnen',
      'Open nutrition log': 'Ernährungstagebuch öffnen',
      'Open nutrition tips': 'Ernährungstipps öffnen',
      'Open outcome timeline': 'Ergebnis-Zeitleiste öffnen',
      'Open payback planner': 'Amortisationsplaner öffnen',
      'Open plan acknowledgment': 'Planbestätigung öffnen',
      'Open pressure relief proof': 'Nachweis der Druckentlastung öffnen',
      'Open recommendation weighting': 'Gewichtung der Empfehlungen öffnen',
      'Open recovery budget': 'Regenerationsbudget öffnen',
      'Open recovery debt ledger': 'Regenerationsschuld-Konto öffnen',
      'Open recovery delta proof': 'Regenerations-Delta-Nachweis öffnen',
      'Open replay': 'Wiederholung öffnen',
      'Open resource vault': 'Ressourcentresor öffnen',
      'Open revalidation ROI': 'Revalidierungs-ROI öffnen',
      'Open revalidation cascade': 'Revalidierungskaskade öffnen',
      'Open revalidation deferral': 'Revalidierungs-Aufschub öffnen',
      'Open revalidation opportunity cost':
          'Opportunitätskosten der Revalidierung öffnen',
      'Open revalidation payload': 'Revalidierungs-Payload öffnen',
      'Open revalidation regret': 'Revalidierungs-Regret öffnen',
      'Open revalidation trigger map': 'Trigger-Karte der Revalidierung öffnen',
      'Open review inbox': 'Prüf-Posteingang öffnen',
      'Open rivals': 'Rivalen öffnen',
      'Open rule engine': 'Regel-Engine öffnen',
      'Open saved watchlist': 'Gespeicherte Beobachtungsliste öffnen',
      'Open season journey': 'Saisonreise öffnen',
      'Open share cards': 'Teilen-Karten öffnen',
      'Open shop': 'Shop öffnen',
      'Open signal acquisition': 'Signalerfassung öffnen',
      'Open signal conflict resolver': 'Signalkonflikt-Löser öffnen',
      'Open social hub': 'Social Hub öffnen',
      'Open story': 'Story öffnen',
      'Open strain spend map': 'Karte des Belastungsverbrauchs öffnen',
      'Open streak board': 'Streak-Board öffnen',
      'Open stress cost allocator': 'Stresskosten-Verteiler öffnen',
      'Open team mode': 'Teammodus öffnen',
      'Open the full Performance Lab': 'Das komplette Leistungslabor öffnen',
      'Open the right action first so this section feels like momentum, not just archived effort.':
          'Öffne zuerst die richtige Aktion, damit sich dieser Bereich nach Schwung anfühlt und nicht nur nach archivierter Arbeit.',
      'Open training': 'Training öffnen',
      'Open trust arbitration': 'Vertrauens-Arbitrierung öffnen',
      'Open watchlist': 'Merkliste öffnen',
      'Open weekly autopilot': 'Wöchentlichen Autopiloten öffnen',
      'Outdoor': 'Freiluft',
      'Outdoor sessions should visibly move the season map, not disappear after upload.':
          'Outdoor-Einheiten sollten die Saisonkarte sichtbar bewegen und nicht nach dem Upload verschwinden.',
      'Overlay Studio': 'Overlay-Studio',
      'PERFORMANCE FOCUS': 'LEISTUNGSFOKUS',
      'PERFORMANCE NUTRITION EDUCATION': 'WISSEN ZUR LEISTUNGSERNÄHRUNG',
      'PHASE GOAL': 'PHASENZIEL',
      'POKLADNA FRAKCE': 'FRAKTIONSKASSE',
      'PREMIUM REWARD LOUNGE': 'PREMIUM-BELOHNUNGSLOUNGE',
      'Pain flag': 'Schmerzmarker',
      'Payback Planner': 'Rückzahlungsplaner',
      'Pennation angle': 'Fiederungswinkel',
      'People you follow stay visible here, so the athletics tab becomes personal instead of generic.':
          'Die Leute, denen du folgst, bleiben hier sichtbar, damit der Leichtathletik-Tab persönlich wird statt generisch.',
      'Performance Card': 'Leistungskarte',
      'Performance Chart': 'Leistungsdiagramm',
      'Performance Ladder': 'Leistungsleiter',
      'Periodization Module': 'Periodisierungsmodul',
      'Personal Records': 'Persönliche Rekorde',
      'Phase exit criteria': 'Ausstiegskriterien der Phase',
      'Phase fit': 'Passung zur Phase',
      'Phase guardrails': 'Leitplanken der Phase',
      'Physiological CSA': 'Physiologische CSA',
      'Pick the runner model that appears in the campus and in every race.':
          'Wähle das Läufermodell, das im Campus und in jedem Rennen erscheint.',
      'Plan stability': 'Planstabilität',
      'Point camera at the barcode': 'Richte die Kamera auf den Barcode',
      'Pojmenuj build': 'Build benennen',
      'Post-session readout': 'Auswertung nach der Einheit',
      'Premium academy progression hub':
          'Premium-Hub für den Akademie-Fortschritt',
      'Price the cost of waiting too long versus refreshing too early.':
          'Beziffere, was zu langes Warten kostet – und was ein zu frühes Aktualisieren kostet.',
      'Priority race': 'Prioritätswettkampf',
      'Priority stack': 'Prioritäten-Stack',
      'Pro coach roadmap': 'Pro-Coach-Roadmap',
      'Profile Overview': 'Profilübersicht',
      'Profile focus rail': 'Fokus-Leiste im Profil',
      'Progress': 'Fortschritt',
      'Progress snapshot': 'Fortschritts-Momentaufnahme',
      'Progression timeline': 'Zeitleiste der Progression',
      'Prove what actually works instead of collecting infinite advice.':
          'Beweise, was wirklich funktioniert, statt endlos Ratschläge zu sammeln.',
      'Quick Actions': 'Schnellaktionen',
      'Quick Zone Access': 'Schneller Zonenzugriff',
      'Quick symptom logging': 'Symptome schnell erfassen',
      'Quick take': 'Kurzfazit',
      'Quick-add amount updated in Library.':
          'Menge für das Schnell-Hinzufügen in der Bibliothek aktualisiert.',
      'RAW GENOTYPE FILE SECURE VAULT':
          'SICHERER TRESOR FÜR ROHE GENOTYP-DATEIEN',
      'READINESS': 'BEREITSCHAFT',
      'RECOMMENDED NEXT STEP': 'EMPFOHLENER NÄCHSTER SCHRITT',
      'RECOMMENDED WORKOUTS': 'EMPFOHLENE WORKOUTS',
      'RESET': 'ZURÜCKSETZEN',
      'RIVAL': 'RIVALE',
      'RIVALS & RANKINGS': 'RIVALEN & RANGLISTEN',
      'RUNCYRA ("we", "our", or "us") is committed to protecting your privacy. This Privacy Policy explains how we collect, use, disclose, and safeguard your information when you use our endurance fitness application.':
          'RUNCYRA ("wir", "unser" oder "uns") verpflichtet sich, deine Privatsphäre zu schützen. Diese Datenschutzerklärung erläutert, wie wir deine Daten erheben, verwenden, offenlegen und schützen, wenn du unsere Ausdauer-Fitness-App nutzt.',
      'RUNCYRA is an endurance fitness tracking application that allows users to log training activities, track performance metrics, analyze workouts, and sync data with third-party services like Strava.':
          'RUNCYRA ist eine App zum Tracking von Ausdauertraining, mit der Nutzer Trainingsaktivitäten protokollieren, Leistungsmetriken verfolgen, Workouts analysieren und Daten mit Drittanbieterdiensten wie Strava synchronisieren können.',
      'Race execution confidence': 'Vertrauen in die Rennumsetzung',
      'Race readiness': 'Wettkampfbereitschaft',
      'Race runway': 'Anlauf zum Wettkampf',
      'Race strategy': 'Rennstrategie',
      'Race this event to enter the ladder.':
          'Bestreite diesen Wettkampf, um in die Rangliste zu kommen.',
      'Rank Tiers': 'Rangstufen',
      'Rankings are estimated from your personal bests against World Athletics reference times. Wind-assisted marks do not count.':
          'Die Platzierungen werden aus deinen persönlichen Bestleistungen im Vergleich zu den Referenzzeiten von World Athletics geschätzt. Windunterstützte Leistungen zählen nicht.',
      'Readiness Breakdown': 'Readiness-Aufschlüsselung',
      'Readiness check-in': 'Readiness-Check-in',
      'Readiness decay risk': 'Risiko sinkender Bereitschaft',
      'Readiness windows': 'Bereitschaftsfenster',
      'Real World Bridge': 'Brücke zur realen Welt',
      'Recent XP Activity': 'Letzte XP-Aktivität',
      'Recipe ingredients': 'Zutaten des Rezepts',
      'Recommendation Weighting': 'Gewichtung der Empfehlungen',
      'Recommended Stacks': 'Empfohlene Stacks',
      'Record Activity': 'Aktivität aufzeichnen',
      'Recovery Alerts': 'Regenerations-Warnungen',
      'Recovery Debt Ledger': 'Regenerationsschulden-Konto',
      'Recovery Delta Proof': 'Nachweis des Recovery-Deltas',
      'Recovery confidence': 'Konfidenz der Regeneration',
      'Recovery contour': 'Regenerations-Kontur',
      'Recovery ladder': 'Regenerationsleiter',
      'Recovery protocol': 'Regenerationsprotokoll',
      'Rekordy': 'Rekorde',
      'Remove Badge': 'Abzeichen entfernen',
      'Remove Default': 'Standard entfernen',
      'Remove route': 'Route entfernen',
      'Replan confidence': 'Vertrauen in die Neuplanung',
      'Replan watch': 'Umplanungs-Überwachung',
      'Replay the choices, not just the score.':
          'Spiel die Entscheidungen noch einmal ab, nicht nur das Ergebnis.',
      'Resource allocation': 'Ressourcenverteilung',
      'Rest or very light movement. Keep the day clean and let freshness come back.':
          'Ruhe oder sehr lockere Bewegung. Halte den Tag sauber und lass die Frische zurückkommen.',
      'Restore strong data with the smallest next steps that matter most.':
          'Bring die Datenqualität mit den kleinsten nächsten Schritten zurück, die am meisten zählen.',
      'Retire': 'Ausmustern',
      'Retire Equipment': 'Ausrüstung ausmustern',
      'Retry': 'Erneut versuchen',
      'Retry Connection': 'Verbindung erneut versuchen',
      'Return Path': 'Rückweg',
      'Revalidation Opportunity Cost': 'Opportunitätskosten der Revalidierung',
      'Revalidation Payload': 'Revalidierungs-Payload',
      'Revalidation Trigger Map': 'Karte der Revalidierungs-Trigger',
      'Reward Station': 'Belohnungsstation',
      'Reward history': 'Belohnungsverlauf',
      'Reward ladder progress': 'Fortschritt auf der Belohnungsleiter',
      'Rewarded AdMob ads give bonus XP and help keep the game alive. First watch is 50 XP, then five more are 10 XP each.':
          'Belohnte AdMob-Anzeigen bringen dir Bonus-XP und halten das Spiel am Leben. Das erste Ansehen bringt 50 XP, die nächsten fünf je 10 XP.',
      'Risk alerts': 'Risikowarnungen',
      'Rival Chase': 'Rivalenjagd',
      'Rival Pressure': 'Rivalendruck',
      'Rival Pulse': 'Rivalen-Puls',
      'Route': 'Route',
      'Route imported successfully': 'Route erfolgreich importiert',
      'Route overlay': 'Routen-Overlay',
      'Runner identity': 'Läufer-Identität',
      'SCREEN TIME': 'BILDSCHIRMZEIT',
      'SEBRAT': 'EINSAMMELN',
      'SELECT DISCIPLINE': 'DISZIPLIN WÄHLEN',
      'SITEMAP & BIO-NETWORK': 'SITEMAP & BIO-NETZWERK',
      'SOVEREIGN BREATH COACH': 'SOUVERÄNER ATEM-COACH',
      'START LIST': 'STARTLISTE',
      'STREAK MULTIPLIER': 'SERIEN-MULTIPLIKATOR',
      'Safe world mode is active so the game can run without crashing while the heavy world renderer is isolated.':
          'Der sichere Weltmodus ist aktiv, damit das Spiel ohne Abstürze läuft, während der schwere Welt-Renderer isoliert ist.',
      'Satellite': 'Satellit',
      'Satellite Trails': 'Satellitenspuren',
      'Save Changes': 'Änderungen speichern',
      'Save Training Session': 'Trainingseinheit speichern',
      'Edit Training Session': 'Trainingseinheit bearbeiten',
      'Add Training Session': 'Trainingseinheit hinzufügen',
      'Please enter distance': 'Bitte Distanz eingeben',
      'Please enter a valid distance': 'Bitte eine gültige Distanz eingeben',
      'Please enter duration': 'Bitte Dauer eingeben',
      'Save check-in': 'Check-in speichern',
      'Save quick add': 'Schnelleintrag speichern',
      'Save recipe': 'Rezept speichern',
      'Save review': 'Bewertung speichern',
      'Save to Personal Library': 'In persönlicher Bibliothek speichern',
      'Saved stories become more valuable when they are treated like a return path with editorial intent, not a list you forget after tapping bookmark.':
          'Gespeicherte Storys gewinnen an Wert, wenn du sie wie einen Rückweg mit redaktioneller Absicht behandelst und nicht wie eine Liste, die du nach dem Tippen auf das Lesezeichen vergisst.',
      'Scan Food Barcode': 'Lebensmittel-Barcode scannen',
      'Science-Based Targets': 'Wissenschaftlich fundierte Ziele',
      'Seamlessly transition to active virtual zones':
          'Wechsle nahtlos in aktive virtuelle Zonen',
      'Season Journey': 'Saisonreise',
      'Season Objectives': 'Saisonziele',
      'Season context': 'Saison-Kontext',
      'Season roadmap': 'Saison-Fahrplan',
      'Season spotlight': 'Saison-Spotlight',
      'Select Duration': 'Dauer wählen',
      'Select a coach persona to guide you via real-time commentary.':
          'Wähle eine Coach-Persona, die dich mit Live-Kommentaren durch das Training führt.',
      'Select activities to import': 'Aktivitäten zum Importieren auswählen',
      'Selected splits': 'Ausgewählte Splits',
      'Server Contract Ready': 'Server-Contract bereit',
      'Serving Definition': 'Portionsdefinition',
      'Session Focus': 'Fokus der Einheit',
      'Session cost map': 'Kostenkarte der Einheiten',
      'Set as Default': 'Als Standard Festlegen',
      'Share a clean spotlight card so athletics feels like a story worth passing on, not only browsing.':
          'Teile eine klare Spotlight-Karte, damit sich Leichtathletik wie eine Geschichte anfühlt, die man weitergibt, und nicht nur durchblättert.',
      'Share the daily snapshot as a compact athlete update.':
          'Teile den Tages-Snapshot als kompaktes Athleten-Update.',
      'Shareable athlete cards': 'Teilbare Athleten-Karten',
      'Short signals worth your attention before you compare longer trends.':
          'Kurze Signale, die deine Aufmerksamkeit verdienen, bevor du längere Trends vergleichst.',
      'Short-term heat, training consistency and academy output in one cleaner block.':
          'Kurzfristige Intensität, Trainingskonstanz und Akademie-Output in einem übersichtlicheren Block.',
      'Show the body change only where synced evidence can back it.':
          'Zeige die Körperveränderung nur dort, wo synchronisierte Daten sie belegen.',
      'Show the cost of waiting before weak confidence silently compounds.':
          'Zeig, was Warten kostet, bevor sich schwache Konfidenz still aufsummiert.',
      'Showcase Badges': 'Ausgestellte Abzeichen',
      'Signal Acquisition Planner': 'Planer zur Signalerfassung',
      'Signal Conflict Resolver': 'Auflösung von Signalkonflikten',
      'Signal blind spots': 'Blinde Flecken im Signal',
      'Signals to carry forward': 'Signale, die du mitnehmen solltest',
      'Simple Mode Active': 'Einfacher Modus aktiv',
      'Simulate Tomorrow\\\'s Workout': 'Morgiges Training Simulieren',
      'Sledovat reklamu (+3 starty)': 'Werbung ansehen (+3 Starts)',
      'Sleep Need': 'Schlafbedarf',
      'Sleep Timing Coach': 'Schlaf-Timing-Coach',
      'Smart Insole Telemetry': 'Smart-Insole-Telemetrie',
      'Smart Scaling': 'Intelligente Skalierung',
      'Social Hub': 'Social Hub',
      'Sources': 'Quellen',
      'Split cues': 'Split-Hinweise',
      'Splits': 'Splits',
      'Spotlight Leader': 'Leader im Rampenlicht',
      'Stadium, lab and shop are all inside one interactive academy campus.':
          'Stadion, Labor und Shop liegen alle auf einem interaktiven Akademie-Campus.',
      'Start Race': 'Rennen starten',
      'Start Recording': 'Aufzeichnung starten',
      'Start saving stories in the newsroom so this becomes a genuine return path instead of a one-pass feed.':
          'Fang an, Beiträge im Newsroom zu speichern, damit daraus ein echter Rückkehrpunkt wird und kein Feed für einen einzigen Durchgang.',
      'Stimulus coverage': 'Reizabdeckung',
      'Storyline Radar': 'Storyline-Radar',
      'Strain Target': 'Belastungsziel',
      'Strategic patience': 'Strategische Geduld',
      'Streaks with meaning': 'Serien mit Bedeutung',
      'Stress balance': 'Belastungsbilanz',
      'Strict low-fiber, high carb sequence (10g/kg BW) to saturate muscle glycogen stores.':
          'Strikte ballaststoffarme, kohlenhydratreiche Sequenz (10g/kg BW) zur Sättigung der Muskelglykogenspeicher.',
      'Styl mapy': 'Kartenstil',
      'Success markers': 'Erfolgsmarker',
      'Supplement Routine': 'Supplement-Routine',
      'Support bottleneck': 'Support-Engpass',
      'Support pressure': 'Druck der Unterstützung',
      'Synced 10.0 km & 150m elevation to club.':
          '10.0 km & 150m Höhenmeter mit dem Club synchronisiert.',
      'TOP LISTS': 'BESTENLISTEN',
      'TRAINING': 'TRAINING',
      'TRAINING STORY': 'TRAININGSGESCHICHTE',
      'Tap + to log your first training':
          'Tippe auf +, um dein erstes Training einzutragen',
      'Tap a module for a practical deep dive (key concepts, numbers to remember, and action steps).':
          'Tippe auf ein Modul für einen praktischen Deep Dive (Kernkonzepte, Zahlen zum Merken und konkrete Schritte).',
      'Tap any day to open nutrition + training together':
          'Tippe auf einen beliebigen Tag, um Ernährung + Training zusammen zu öffnen',
      'Tap the chart to inspect each point.':
          'Tippe auf das Diagramm, um die einzelnen Punkte anzusehen.',
      'Taper shield': 'Taper-Schild',
      'Target goals updated!': 'Zielvorgaben aktualisiert!',
      'Team Mode': 'Team-Modus',
      'Termination': 'Beendigung',
      'Terrain': 'Gelände',
      'Thanks for the support': 'Danke für die Unterstützung',
      'The App and its original content, features, and functionality are owned by RUNCYRA and are protected by international copyright, trademark, and other intellectual property laws. You retain ownership of any data you submit to the App.':
          'Die App sowie ihre ursprünglichen Inhalte, Funktionen und Funktionalitäten sind Eigentum von RUNCYRA und durch internationale Urheberrechts-, Markenrechts- und sonstige Gesetze zum Schutz geistigen Eigentums geschützt. Das Eigentum an allen Daten, die du in der App übermittelst, bleibt bei dir.',
      'The App may integrate with third-party services like Strava. Your use of these services is subject to their respective terms and privacy policies. We are not responsible for the content, practices, or availability of any third-party services.':
          'Die App kann mit Diensten Dritter wie Strava integriert werden. Deine Nutzung dieser Dienste unterliegt deren jeweiligen Bedingungen und Datenschutzrichtlinien. Wir sind nicht verantwortlich für Inhalte, Praktiken oder Verfügbarkeit von Diensten Dritter.',
      'The App provides fitness tracking and analytics tools. While we strive to ensure data accuracy, we cannot guarantee the precision of all measurements (heart rate, pace, distance, elevation, etc.). Use the data as a reference tool, not as medical or professional advice.\\n\\nConsult with qualified professionals for training programs, health assessments, or any medical concerns.':
          'Die App stellt Tools für Fitness-Tracking und Analyse bereit. Wir bemühen uns um korrekte Daten, können die Genauigkeit aller Messwerte (Herzfrequenz, Pace, Distanz, Höhenmeter usw.) jedoch nicht garantieren. Nutze die Daten als Orientierung, nicht als medizinische oder professionelle Beratung.\\n\\nWende dich bei Trainingsplänen, Gesundheitsbewertungen oder medizinischen Fragen an qualifizierte Fachleute.',
      'The academy should feel like a season story, not a disconnected collection of stats.':
          'Die Akademie soll sich wie eine Saisongeschichte anfühlen, nicht wie eine zusammenhanglose Sammlung von Statistiken.',
      'The app and backend now agree on a leaderboard snapshot shape with `top200`, `aroundUser`, `currentUser`, live status and cut line metadata. Once the server starts sending real data, this screen will switch over without fake placeholders.':
          'App und Backend nutzen jetzt dieselbe Form des Leaderboard-Snapshots mit `top200`, `aroundUser`, `currentUser`, Live-Status und Cut-Line-Metadaten. Sobald der Server echte Daten sendet, schaltet dieser Bildschirm ohne Fake-Platzhalter um.',
      'The biggest drivers versus the previous meaningful synced day.':
          'Die größten Treiber im Vergleich zum letzten aussagekräftigen synchronisierten Tag.',
      'The coach should make it obvious what matters most right now instead of treating every recommendation as equally urgent.':
          'Der Coach sollte klar zeigen, was gerade am wichtigsten ist, statt jede Empfehlung als gleich dringend zu behandeln.',
      'The coach should show what it knows, what it is inferring, and what would make the decision sharper.':
          'Der Coach sollte zeigen, was er weiß, was er ableitet und was die Entscheidung schärfer machen würde.',
      'The combination of your cumulative recovery budget and training maturity indicates that focusing on consistency today yields the greatest long-term endurance adaptation.':
          'Die Kombination aus deinem kumulativen Erholungsbudget und deiner Trainingsreife zeigt, dass ein Fokus auf Konstanz heute die größte langfristige Ausdaueranpassung bringt.',
      'The current activity will be lost and not saved to training log.':
          'Die aktuelle Aktivität geht verloren und wird nicht im Trainingstagebuch gespeichert.',
      'The dashboard is connected, but it still needs a few usable Apple Health samples before today can be scored well.':
          'Das Dashboard ist verbunden, braucht aber noch ein paar brauchbare Apple-Health-Werte, bevor der heutige Tag sauber bewertet werden kann.',
      'The fastest reason to come back tomorrow is a rival who is still just ahead of you.':
          'Der schnellste Grund, morgen wiederzukommen, ist ein Rivale, der immer noch knapp vor dir liegt.',
      'The game becomes stickier when today\\\'s season objectives are explicit instead of hidden inside scattered numbers.':
          'Das Spiel bindet stärker, wenn die heutigen Saisonziele klar benannt sind statt versteckt in verstreuten Zahlen.',
      'The most common fuel actions should be one tap away, not hidden behind scrolling and category choices.':
          'Die häufigsten Aktionen rund ums Auftanken sollten einen Tipp entfernt sein, nicht hinter Scrollen und Kategorieauswahl versteckt.',
      'The point of this board is not generic sharing. It gives the athlete a short list of outputs that already have narrative tension, useful proof, and a next move.':
          'Bei diesem Board geht es nicht um generisches Teilen. Es gibt dem Athleten eine kurze Liste von Ergebnissen, die bereits narrative Spannung, brauchbare Belege und einen nächsten Schritt haben.',
      'The profile should introduce the athlete system in four simple lanes before exposing the full archive.':
          'Das Profil sollte das Athletensystem in vier einfachen Bahnen vorstellen, bevor es das vollständige Archiv freigibt.',
      'The watchlist should show the strongest and freshest signals from the names you already care about, not ask you to rediscover them in the full rankings every time.':
          'Die Watchlist soll die stärksten und frischesten Signale von den Namen zeigen, die dich ohnehin interessieren, statt dich jedes Mal in der kompletten Rangliste neu suchen zu lassen.',
      'These Terms shall be governed by and construed in accordance with applicable laws, without regard to its conflict of law provisions.':
          'Diese Bedingungen unterliegen den geltenden Gesetzen und werden nach diesen ausgelegt, ohne Rücksicht auf deren kollisionsrechtliche Bestimmungen.',
      'These are simple default rules the athlete can follow without negotiating every situation from scratch.':
          'Das sind einfache Standardregeln, denen der Athlet folgen kann, ohne jede Situation neu aushandeln zu müssen.',
      'These are the highest-leverage inputs to improve coach accuracy next, not just more data for the sake of data.':
          'Das sind die wirkungsvollsten Eingaben, um die Genauigkeit des Coachs als Nächstes zu verbessern – nicht einfach mehr Daten um der Daten willen.',
      'These are the highest-value next moves right now, not the longest possible to-do list.':
          'Das sind gerade die wertvollsten nächsten Schritte, nicht die längstmögliche To-do-Liste.',
      'These are the missing anchors that still limit how precise the coach can be about performance and progression.':
          'Das sind die fehlenden Anker, die noch begrenzen, wie präzise der Coach bei Leistung und Progression sein kann.',
      'These are the moments in the week where small decisions have outsized consequences.':
          'Das sind die Momente der Woche, in denen kleine Entscheidungen übergroße Folgen haben.',
      'These are the next places where the coach sees real upside, without pretending every improvement has to come from adding more training.':
          'Das sind die nächsten Stellen, an denen der Coach echtes Potenzial sieht, ohne so zu tun, als müsste jede Verbesserung aus mehr Training kommen.',
      'These are the places where the coach still does not see clearly enough and has to infer more than ideal.':
          'Das sind die Stellen, an denen der Coach noch nicht klar genug sieht und mehr ableiten muss, als ideal wäre.',
      'These are the places where the week is most likely to lose value inside real life, not just inside the training theory.':
          'Das sind die Stellen, an denen die Woche am ehesten im echten Leben an Wert verliert, nicht nur in der Trainingstheorie.',
      'These are the sessions or decision points carrying the biggest cost in the week, so the user knows what deserves protection.':
          'Das sind die Einheiten oder Entscheidungspunkte mit den höchsten Kosten in der Woche, damit der Nutzer weiß, was Schutz verdient.',
      'These are the sessions that actually carry the week. Everything else should support them instead of competing with them.':
          'Das sind die Einheiten, die die Woche wirklich tragen. Alles andere sollte sie stützen, statt mit ihnen zu konkurrieren.',
      'These are the signs that the week is actually working, plus the traps that usually make it look productive while leaking value.':
          'Das sind die Anzeichen dafür, dass die Woche wirklich funktioniert – plus die Fallen, die sie produktiv aussehen lassen, während Wert verloren geht.',
      'These are the small repeated actions that make the plan more likely to work in real life.':
          'Das sind die kleinen, wiederholten Handlungen, die den Plan im echten Leben eher aufgehen lassen.',
      'These are the things most likely to reduce the value of the block if they are ignored.':
          'Das sind die Dinge, die den Wert des Blocks am ehesten mindern, wenn du sie ignorierst.',
      'These are the windows in the week where readiness should either be protected, restored, or spent carefully.':
          'Das sind die Fenster in der Woche, in denen Bereitschaft entweder geschützt, wiederhergestellt oder bewusst eingesetzt werden sollte.',
      'These live values now drive the actual game loop in the Game tab.':
          'Diese Live-Werte steuern jetzt die eigentliche Game-Loop im Tab „Spiel“.',
      'These rules make the coach easier to use under pressure, because the response is already decided before the moment gets noisy.':
          'Diese Regeln machen den Coach unter Druck einfacher nutzbar, weil die Reaktion schon feststeht, bevor der Moment hektisch wird.',
      'Third-Party Integrations': 'Integrationen von Drittanbietern',
      'Third-Party Services': 'Dienste von Drittanbietern',
      'This is a preview only — your logged numbers above stay untouched.':
          'Das ist nur eine Vorschau — deine oben erfassten Zahlen bleiben unberührt.',
      'This is the capability map that takes the product from a good planner to a real performance coach.':
          'Das ist die Fähigkeitskarte, die das Produkt von einem guten Planer zu einem echten Performance-Coach macht.',
      'This is the editorial layer behind the list.':
          'Das ist die redaktionelle Ebene hinter der Liste.',
      'This is the main athletics destination.':
          'Das ist der zentrale Leichtathletik-Bereich.',
      'This is where athletics stops being generic and starts feeling like your own return loop.':
          'Hier hört Leichtathletik auf, generisch zu sein, und fühlt sich an wie deine eigene Rückkehrschleife.',
      'This is where the coach decides whether the week should be protected, trimmed, or structurally rebuilt.':
          'Hier entscheidet der Coach, ob die Woche geschützt, gekürzt oder strukturell neu gebaut wird.',
      'This is where the coach judges how the current 7-day horizon was actually absorbed, not just how it looked on paper.':
          'Hier beurteilt der Coach, wie der aktuelle 7-Tage-Horizont tatsächlich verarbeitet wurde – nicht nur, wie er auf dem Papier aussah.',
      'This is your personal newsroom queue, not just a bookmark pile.':
          'Das ist deine persönliche Newsroom-Warteschlange, nicht nur ein Stapel Lesezeichen.',
      'This profile stays focused on the essentials first: identity, recovery, and the next practical lane. Deep diagnostics and command surfaces are still here, but only after you explicitly open them.':
          'Dieses Profil hält sich zuerst an das Wesentliche: Identität, Regeneration und die nächste praktische Spur. Tiefe Diagnostik und Steuerflächen sind weiterhin da, aber erst, wenn du sie ausdrücklich öffnest.',
      'This ring is meant to make the trend readable in one glance first, then explain the number on tap.':
          'Dieser Ring soll den Trend zuerst auf einen Blick lesbar machen und die Zahl dann beim Antippen erklären.',
      'This section hit a snag.\\nTry again in a moment.':
          'In diesem Abschnitt gab es ein Problem.\\nVersuch es gleich noch einmal.',
      'This sheet merges both worlds for the same day, so you can review food and workouts side by side.':
          'Diese Übersicht führt beide Welten für denselben Tag zusammen, damit du Ernährung und Training nebeneinander prüfen kannst.',
      'This will permanently delete this training session.':
          'Diese Trainingseinheit wird endgültig gelöscht.',
      'Timing windows': 'Zeitfenster',
      'Tip: in Apple Health allow Sleep, Steps, Resting Heart Rate, HRV and Workouts. Then come back here and refresh.':
          'Tipp: Erlaube in Apple Health Schlaf, Schritte, Ruheherzfrequenz, HRV und Workouts. Komm dann hierher zurück und aktualisiere.',
      'To the maximum extent permitted by law, RUNCYRA shall not be liable for any indirect, incidental, special, consequential, or punitive damages, or any loss of profits or revenues, or loss of data arising out of your use or inability to use the App.':
          'Soweit gesetzlich zulässig, haftet RUNCYRA nicht für indirekte, zufällige, besondere, Folge- oder Strafschäden, für entgangene Gewinne oder Einnahmen oder für Datenverluste, die sich aus deiner Nutzung oder der Unmöglichkeit der Nutzung der App ergeben.',
      'To use certain features of the App, you may need to create an account. You are responsible for:\\n\\n• Maintaining the confidentiality of your login credentials\\n• All activities that occur under your account\\n• Notifying us immediately of any unauthorized use\\n\\nWe reserve the right to suspend or terminate accounts that violate these terms.':
          'Um bestimmte Funktionen der App zu nutzen, musst du unter Umständen ein Konto erstellen. Du bist verantwortlich für:\\n\\n• Die Vertraulichkeit deiner Anmeldedaten\\n• Alle Aktivitäten, die unter deinem Konto stattfinden\\n• Die sofortige Meldung jeder unbefugten Nutzung\\n\\nWir behalten uns das Recht vor, Konten zu sperren oder zu löschen, die gegen diese Bedingungen verstoßen.',
      'Today Card': 'Heute-Karte',
      'Tomorrow preview': 'Vorschau auf morgen',
      'Top List Board': 'Bestenliste',
      'Total': 'Gesamt',
      'Track each PB, unlock a level for every discipline and instantly see what mark unlocks the next tier.':
          'Verfolge jede PB, schalte für jede Disziplin ein Level frei und sieh sofort, welche Leistung die nächste Stufe öffnet.',
      'Track meals, hydration and supplements with a much clearer day-by-day story.':
          'Verfolge Mahlzeiten, Hydration und Supplemente mit einer viel klareren Tag-für-Tag-Story.',
      'Track what the day is borrowing from tomorrow and what is paying it back.':
          'Verfolge, was sich der Tag vom Morgen leiht und was es wieder zurückzahlt.',
      'Track your physical adaptation using actual Banister fitness curves and Gabbett ACWR ratio.':
          'Verfolge deine körperliche Anpassung mit echten Banister-Fitnesskurven und der Gabbett-ACWR-Ratio.',
      'Train, race and build your athletics career.':
          'Trainiere, tritt an und baue deine Leichtathletik-Karriere auf.',
      'Training Action Deck': 'Trainings-Aktionsdeck',
      'Training Calendar': 'Trainingskalender',
      'Training Load Diagnostics': 'Trainingslast-Diagnostik',
      'Training Log': 'Trainingstagebuch',
      'Training Pulse': 'Trainingspuls',
      'Training identity': 'Trainingsidentität',
      'Training load is high (>75%). Risk of injury elevated. Consider a Recovery session.':
          'Trainingsbelastung ist hoch (>75%). Verletzungsrisiko erhöht. Erwäge eine Recovery-Einheit.',
      'Traveling to start': 'Unterwegs zum Start',
      'Trend': 'Trend',
      'Try again': 'Erneut versuchen',
      'Try changing the region, source, or turning off the "official only" filter.':
          'Versuch, die Region oder die Quelle zu ändern oder den Filter "nur offiziell" auszuschalten.',
      'Turn recovery debt into a concrete repayment plan.':
          'Verwandle Regenerationsschulden in einen konkreten Rückzahlungsplan.',
      'Turn the list into a quick editorial read: where the freshest marks came from, who owns the strongest venue signal, and what nation is showing up repeatedly near the top.':
          'Mach aus der Liste eine schnelle redaktionelle Lesart: woher die frischesten Leistungen kamen, wer das stärkste Signal an einem Austragungsort hat und welche Nation immer wieder ganz oben auftaucht.',
      'Unable to load Game Mode right now.':
          'Der Spielmodus kann gerade nicht geladen werden.',
      'Unlock badges in the Challenges tab!':
          'Schalte im Tab Herausforderungen Abzeichen frei!',
      'Updating biological cues...':
          'Biologische Signale werden aktualisiert...',
      'Use this for cold, fever, systemic symptoms, or feeling clearly unwell.':
          'Nutze das bei Erkältung, Fieber, systemischen Symptomen oder wenn du dich deutlich unwohl fühlst.',
      'Use this when there is a mechanical issue, not just normal fatigue.':
          'Nutze das, wenn ein mechanisches Problem vorliegt, nicht nur normale Müdigkeit.',
      'User Accounts': 'Nutzerkonten',
      'Using Mifflin-St Jeor equation and athletic multipliers for precision results.':
          'Nutzt die Mifflin-St-Jeor-Formel und sportliche Multiplikatoren für präzise Ergebnisse.',
      'VO2MAX ESTIMATE': 'VO2MAX-SCHÄTZUNG',
      'VO2 Max Estimate': 'VO2max-Schätzung',
      'Heart Rate Zones': 'Herzfrequenzzonen',
      'Pace Zones': 'Pace-Zonen',
      'Power Zones': 'Leistungszonen',
      'Speed Zones': 'Geschwindigkeitszonen',
      'Running Power Zones': 'Lauf-Leistungszonen',
      'Cycling Power Zones': 'Rad-Leistungszonen',
      'Equipment & Gear': 'Ausrüstung & Schuhe',
      'Track mileage, wear limits, and optimal gear rotation across training sessions.':
          'Verfolge Kilometerstand, Verschleißgrenzen und optimale Ausrüstungsrotation über alle Trainingseinheiten.',
      'Linked runs and rides feed mileage directly into your shoes and bikes.':
          'Verknüpfte Läufe und Fahrten zählen Kilometer automatisch zu deinen Schuhen und Rädern.',
      'Sensors & Telemetry': 'Sensoren & Telemetrie',
      'Sensor Diagnostics': 'Sensordiagnostik',
      'Biometric Signals Overview': 'Übersicht der Biosignale',
      'Test Sensors & Haptics': 'Sensoren & Haptik testen',
      'Recommended Next Step': 'Empfohlener nächster Schritt',
      'Connected Telemetry Sources': 'VERBUNDENE TELEMETRIE-QUELLEN',
      'Scanning sensor signals...': 'Sensorsignale werden überprüft...',
      'Sensor diagnostics complete': 'Sensordiagnostik abgeschlossen',
      'Train': 'Trainieren',
      'Waiting for data': 'Wartet auf Daten',
      'Unlocked': 'Freigeschaltet',
      'Required Data': 'Erforderliche Daten',
      'Signal Status': 'Signalstatus',
      'VYZVAT NA SOUBOJ (RIVAL PACE CHALLENGE)':
          'ZUM DUELL HERAUSFORDERN (RIVAL PACE CHALLENGE)',
      'View all': 'Alle anzeigen',
      'Visual Directory Map': 'Visuelle Verzeichniskarte',
      'Vygenerovat coach week': 'Coach Week generieren',
      'WEEKEND CLAN RAID EVENT': 'WOCHENEND-CLAN-RAID-EVENT',
      'WHY THIS MATTERS': 'WARUM DAS WICHTIG IST',
      'WIND-AIDED': 'WINDUNTERSTÜTZT',
      'Waiting for enough synced data':
          'Warten auf ausreichend synchronisierte Daten',
      'Waiting for signal': 'Warte auf Signal',
      'Watch ads, earn XP, support the game':
          'Werbung ansehen, XP verdienen, das Spiel unterstützen',
      'Watching rewarded ads helps keep the game online, keeps updates moving and makes the free XP loop possible for everyone.':
          'Das Ansehen von Rewarded Ads hält das Spiel online, treibt Updates voran und macht die kostenlose XP-Schleife für alle möglich.',
      'Watchlist Signals': 'Watchlist-Signale',
      'We collect information you provide directly to us, such as:\\n\\n• Account information (name, email, profile picture)\\n• Training data (activities, routes, heart rate, pace, elevation)\\n• Equipment information (shoes, bikes)\\n• Personal records and achievements\\n\\nWe also collect data from connected services like Strava, including your activities and performance metrics.':
          'Wir erfassen Informationen, die du uns direkt zur Verfügung stellst, zum Beispiel:\\n\\n• Kontoinformationen (Name, E-Mail, Profilbild)\\n• Trainingsdaten (Aktivitäten, Routen, Herzfrequenz, Tempo, Höhenmeter)\\n• Ausrüstungsinformationen (Schuhe, Räder)\\n• Persönliche Bestleistungen und Erfolge\\n\\nWir erfassen außerdem Daten aus verbundenen Diensten wie Strava, einschließlich deiner Aktivitäten und Leistungsmetriken.',
      'We may integrate with third-party services like Strava. These services have their own privacy policies, and we encourage you to review them. We are not responsible for the privacy practices of any third-party services.':
          'Wir binden möglicherweise Dienste von Drittanbietern wie Strava ein. Diese Dienste haben ihre eigenen Datenschutzrichtlinien, und wir empfehlen dir, sie zu lesen. Für die Datenschutzpraktiken von Drittanbieterdiensten sind wir nicht verantwortlich.',
      'We may terminate or suspend your access to the App immediately, without prior notice, for any reason, including breach of these Terms. Upon termination, your right to use the App will cease.':
          'Wir können deinen Zugang zur App jederzeit und ohne vorherige Ankündigung beenden oder sperren, aus jedem Grund, einschließlich eines Verstoßes gegen diese Bedingungen. Mit der Beendigung erlischt dein Recht, die App zu nutzen.',
      'We may update this Privacy Policy from time to time. We will notify you of any changes by posting the new policy in the app and updating the "Last updated" date.':
          'Wir können diese Datenschutzerklärung von Zeit zu Zeit aktualisieren. Über Änderungen informieren wir dich, indem wir die neue Fassung in der App veröffentlichen und das Datum "Zuletzt aktualisiert" anpassen.',
      'We reserve the right to modify these Terms at any time. We will notify you of significant changes by posting the updated terms in the App. Your continued use of the App after such modifications constitutes your acceptance of the modified terms.':
          'Wir behalten uns das Recht vor, diese Bedingungen jederzeit zu ändern. Über wesentliche Änderungen informieren wir dich, indem wir die aktualisierten Bedingungen in der App veröffentlichen. Wenn du die App nach solchen Änderungen weiter nutzt, akzeptierst du damit die geänderten Bedingungen.',
      'We use the information we collect to:\\n\\n• Provide, maintain, and improve our services\\n• Track your training progress and performance\\n• Calculate training zones, streaks, and achievements\\n• Sync data with connected third-party services\\n• Send you notifications about your training\\n• Ensure data accuracy and security':
          'Wir verwenden die erhobenen Informationen für:\\n\\n• Bereitstellung, Wartung und Verbesserung unserer Dienste\\n• Nachverfolgung deines Trainingsfortschritts und deiner Leistung\\n• Berechnung von Trainingszonen, Serien und Erfolgen\\n• Synchronisierung der Daten mit verbundenen Drittanbieterdiensten\\n• Versand von Benachrichtigungen zu deinem Training\\n• Sicherstellung von Datengenauigkeit und Datensicherheit',
      'Week volatility': 'Wochenvolatilität',
      'Weekly Review': 'Wochenrückblick',
      'Weekly architecture': 'Wochenarchitektur',
      'Weekly compliance': 'Wöchentliche Planerfüllung',
      'Weekly strategy memo': 'Wöchentliches Strategie-Memo',
      'Welcome Back Replay': 'Willkommen-zurück-Replay',
      'What To Do Today': 'Was heute zu tun ist',
      'What it means now': 'Was das jetzt bedeutet',
      'What the effort means': 'Was die Anstrengung bedeutet',
      'What to do': 'Was zu tun ist',
      'What to log next': 'Was du als Nächstes erfassen solltest',
      'What today should look like, and how the next 6 days are likely to evolve if you follow the coach cleanly.':
          'Wie der heutige Tag aussehen sollte und wie sich die nächsten 6 Tage voraussichtlich entwickeln, wenn du dem Coach sauber folgst.',
      'Why The Score Moved': 'Warum Sich Der Score Bewegt Hat',
      'Winter': 'Winter',
      'Workload Index (ACWR)': 'Belastungsindex (ACWR)',
      'Workout analysis': 'Trainingsanalyse',
      'World Archive Expansion': 'Welt-Archiv-Erweiterung',
      'World, European, and regional news in one place':
          'Welt-, Europa- und Regionalnews an einem Ort',
      'YOU': 'DU',
      'You agree to use the App only for lawful purposes and in accordance with these Terms. You shall not:\\n\\n• Use the App in any way that violates applicable laws\\n• Attempt to gain unauthorized access to any systems\\n• Interfere with or disrupt the App or servers\\n• Transmit any harmful code or malicious content\\n• Impersonate any person or entity':
          'Du erklärst dich damit einverstanden, die App nur für rechtmäßige Zwecke und in Übereinstimmung mit diesen Bedingungen zu nutzen. Du darfst nicht:\\n\\n• Die App auf eine Weise nutzen, die gegen geltende Gesetze verstößt\\n• Versuchen, unbefugten Zugriff auf Systeme zu erlangen\\n• Die App oder die Server stören oder beeinträchtigen\\n• Schädlichen Code oder bösartige Inhalte übertragen\\n• Dich als eine andere Person oder Organisation ausgeben',
      'You have the right to:\\n\\n• Access your personal data\\n• Correct inaccurate data\\n• Delete your account and data\\n• Export your data in a portable format\\n• Opt out of certain data collection\\n\\nTo exercise these rights, please contact us through the app.':
          'Du hast das Recht:\\n\\n• Auf deine personenbezogenen Daten zuzugreifen\\n• Unrichtige Daten zu berichtigen\\n• Dein Konto und deine Daten zu löschen\\n• Deine Daten in einem portablen Format zu exportieren\\n• Bestimmten Datenerhebungen zu widersprechen\\n\\nUm diese Rechte auszuüben, kontaktiere uns bitte über die App.',
      'Your Rights': 'Deine Rechte',
      'Your dashboard is simplified to reduce cognitive load. Re-enable Athlete or Experimental mode under settings at any time.':
          'Dein Dashboard ist vereinfacht, um die kognitive Last zu senken. Du kannst den Athleten- oder Experimentell-Modus jederzeit in den Einstellungen wieder aktivieren.',
      'Your data is stored securely using industry-standard encryption. We use AWS Serverless as our backend service provider, which maintains appropriate security certifications and protocols.\\n\\nYou can export or delete your data at any time through the app settings.':
          'Deine Daten werden sicher mit branchenüblicher Verschlüsselung gespeichert. Als Backend-Dienstleister nutzen wir AWS Serverless, das über entsprechende Sicherheitszertifizierungen und -protokolle verfügt.\\n\\nDu kannst deine Daten jederzeit in den App-Einstellungen exportieren oder löschen.',
      'Your locker becomes more valuable when it behaves like a rotation advisor, not just a catalog of shoes and gear.':
          'Dein Spind ist mehr wert, wenn er sich wie ein Rotationsberater verhält und nicht nur wie ein Katalog aus Schuhen und Ausrüstung.',
      'Your monthly training cockpit with streaks, load and daily rhythm in one place.':
          'Dein monatliches Trainings-Cockpit mit Serien, Belastung und Tagesrhythmus an einem Ort.',
      'Your profile XP just became more valuable, because Game Mode spends the same wallet.':
          'Deine Profil-XP sind jetzt mehr wert, denn der Spielmodus greift auf dieselbe Brieftasche zu.',
      'Zone Intel': 'Zonen-Intel',
      'Zone snapshot': 'Zonen-Snapshot',
      'built for motion': 'für Bewegung gemacht',
      'entries': 'Einträge',
      'kilometers': 'Kilometer',
      'loading experience': 'Erlebnis wird geladen',
      'profile level': 'Profilstufe',
      'session slots': 'Trainingsslots',
      'tier': 'Stufe',
      '⚡ FIRED UP': '⚡ VOLL AUFGEDREHT',
      '✨ 9:16 Ultra HD Story rendered and copied to clipboard!':
          '✨ 9:16 Ultra HD Story gerendert und in die Zwischenablage kopiert!',
      '🔥 HOT': '🔥 HOT',
      'Lane': 'Bahn',
      'Pin': 'Anheften',
      'Unpin': 'Lösen',
      // Second localisation wave.
      '(YOU)': '(DU)',
      '+1.8 T-score': '+1.8 T-Score',
      '+100 GET': '+100 GET',
      '+110% browning': '+110% Bräunung',
      '+120% ribozomy': '+120% Ribosomen',
      '+150 XP (Agility & Strength)': '+150 XP (Agilität & Kraft)',
      '+32% novotvorba': '+32% Neubildung',
      '+38% K+ / H+ ionty': '+38% K+ / H+ Ionen',
      '+48% exprese': '+48% Expression',
      '+64% plasticita': '+64% Plastizität',
      '+64% transport': '+64% Transport',
      '+74% sekrece': '+74% Sekretion',
      '+76% proliferace': '+76% Proliferation',
      '+78% exprese': '+78% Expression',
      '+82% aktivita': '+82% Aktivität',
      '+82% anabolismus': '+82% Anabolismus',
      '+85% Tyr397': '+85% Tyr397',
      '+88% euchromatin': '+88% Euchromatin',
      '+92% neurotrofin': '+92% Neurotrophine',
      '+94% indukce': '+94% Induktion',
      '-1.2 mmHg': '-1.2 mmHg',
      '-3 hod': '-3 Std',
      '-42% 5-mC metylace': '-42% 5-mC-Methylierung',
      '-6 hod': '-6 Std',
      '-68% smyk na L4-S1': '-68% Scherkraft an L4-S1',
      '0 min': '0 min',
      '0.35 mL/min': '0.35 mL/min',
      '0.38 MPa': '0.38 MPa',
      '0.8 (Undertrained)': '0,8 (untertrainiert)',
      '0.85 mol/mol': '0.85 mol/mol',
      '1.3 (Sweet Spot)': '1.3 (Sweet Spot)',
      '1.42 MPa (14 bar)': '1.42 MPa (14 bar)',
      '1.42 mV RMS': '1.42 mV RMS',
      '1.5 (Danger)': '1.5 (Gefahr)',
      '1.8 μM peak': '1.8 μM Spitze',
      '10 minut (Zrychleno)': '10 Minuten (beschleunigt)',
      '100 BPM (Regenerace)': '100 BPM (Regeneration)',
      '100% feature engagement! All registered features have active usage logs.':
          '100% Feature-Nutzung! Alle registrierten Features haben aktive Nutzungsprotokolle.',
      '12.8 µmol/g/min': '12.8 µmol/g/min',
      '130 mm H₂O hydrostatika': '130 mm H₂O Hydrostatik',
      '14.5 mmHg': '14.5 mmHg',
      '148 BPM': '148 BPM',
      '155 mmol/kg': '155 mmol/kg',
      '165/82 mmHg': '165/82 mmHg',
      '18% posun spektra': '18% Spektralverschiebung',
      '19.2 L/min': '19.2 L/min',
      '19:35 min (3:55/km)': '19:35 min (3:55/km)',
      '2.8 μL/min/g': '2.8 μL/min/g',
      '22 mmHg': '22 mmHg',
      '24 mmol/kg': '24 mmol/kg',
      '25 minut (Standard)': '25 Minuten (Standard)',
      '25% recoil tah': '25% Recoil-Zug',
      '25k mol/s': '25k mol/s',
      '280 kPa': '280 kPa',
      '340 kPa': '340 kPa',
      '360° SKEN...': '360°-SCAN...',
      '38 μmol/g/s': '38 μmol/g/s',
      '380 mmol/kg': '380 mmol/kg',
      '3D CEREBRAL SCANNER': '3D-GEHIRNSCANNER',
      '3D HOLOSKEN GLB': '3D HOLOSKEN GLB',
      '3D SPATIAL AUDIO CO-RUNNER HUD': '3D-RAUMKLANG – MITLÄUFER-HUD',
      '3D SPATIAL PACING & ACOUSTIC CO-RUNNER':
          '3D-RAUMPACING & AKUSTISCHER BEGLEITLÄUFER',
      '42 mmHg': '42 mmHg',
      '420 kPa': '420 kPa',
      '45 minut (Deep work)': '45 Minuten (Deep Work)',
      '6.5 cm posun': '6,5 cm Verschiebung',
      '6.8 mmol/L': '6.8 mmol/L',
      '62 mL/kg/min': '62 mL/kg/min',
      '64 mmol/kg/pH': '64 mmol/kg/pH',
      '68 mmol/kg': '68 mmol/kg',
      '74 mL/100g/min': '74 mL/100g/min',
      '78% hydratace': '78% Hydratation',
      '8.4% objemu': '8.4% des Volumens',
      '9.5 mmHg': '9.5 mmHg',
      '90 min': '90 min',
      '94% saturace': '94% Sättigung',
      '95 MPa UTS': '95 MPa UTS',
      '9:16 Story Studio': '9:16 Story Studio',
      'A command center that explains what to do next.':
          'Ein Kommandozentrum, das dir sagt, was als Nächstes zu tun ist.',
      'A fast self-check helps explain noisy recovery days and gives you the same behavioural depth as coaching apps, without backend AI cost.':
          'Ein schneller Selbstcheck erklärt unruhige Erholungstage und gibt dir dieselbe Verhaltenstiefe wie Coaching-Apps, ohne Backend-KI-Kosten.',
      'A first stack that fits the user before the user has to figure it out.':
          'Ein erster Stack, der zu dir passt, bevor du es selbst herausfinden musst.',
      'A forward view that shows where the curve is bending.':
          'Ein Blick nach vorn, der zeigt, wohin sich die Kurve biegt.',
      'A plan that gets confirmed is stronger than a plan that just gets shared.':
          'Ein Plan, der bestätigt wird, ist stärker als ein Plan, der nur geteilt wird.',
      'A week with rhythm beats a week full of effort.':
          'Eine Woche mit Rhythmus schlägt eine Woche voller Anstrengung.',
      'ACETYLACE H3K9/27ac:': 'ACETYLIERUNG H3K9/27ac:',
      'ACHIEVEMENTS': 'ERFOLGE',
      'ACTIVE': 'AKTIV',
      'ACTIVE CONTRACT': 'AKTIVER VERTRAG',
      'ACTIVITY PHOTO OVERLAY & BRAND PROMO STUDIO':
          'FOTO-OVERLAY FÜR AKTIVITÄTEN & BRAND-PROMO-STUDIO',
      'AChE CLEARANCE:': 'AChE-CLEARANCE:',
      'ADAPTACE & MONITOR STAGNACE': 'ADAPTATION & STAGNATIONSMONITOR',
      'AI Autopilot Plan': 'AI-Autopilot-Plan',
      'AI Coaching Insights': 'KI-Coaching-Erkenntnisse',
      'AI Shadow Duel': 'KI-Schattenduell',
      'AKCE': 'AKTIONEN',
      'AKTIVACE Pax7+:': 'AKTIVIERUNG Pax7+:',
      'AKTIVOVAT': 'AKTIVIEREN',
      'ALCHYMIE': 'ALCHEMIE',
      'ALTITUDE ACCLIMATIZATION & EPO RESPONSE':
          'HÖHENAKKLIMATISATION & EPO-REAKTION',
      'ANALYTICS & PRODUCT HEALTH': 'ANALYSEN & PRODUKTZUSTAND',
      'ANNULUS SMYK:': 'ANNULUS-SCHERUNG:',
      'AR Conquest District': 'AR-Eroberungsviertel',
      'ATHLETE STATS': 'ATHLETEN-STATISTIKEN',
      'AUDIO': 'AUDIO',
      'Academy lesson marked as mastered.':
          'Akademie-Lektion als gemeistert markiert.',
      'Academy progress should stay tied to real-world evidence instead of drifting into theory.':
          'Der Fortschritt in der Akademie muss an reale Belege gebunden bleiben und darf nicht in Theorie abdriften.',
      'Accent Color': 'Akzentfarbe',
      'Accountability Coach': 'Verbindlichkeits-Coach',
      'Action Window': 'Handlungsfenster',
      'Active protocol cleared.': 'Aktives Protokoll gelöscht.',
      'Active sprint cleared.': 'Aktiver Sprint gelöscht.',
      'Acute / Chronic Load': 'Akute / chronische Belastung',
      'Adaptace plazmy, EPO stimulace a hematokrit:':
          'Plasmaanpassung, EPO-Stimulation und Hämatokrit:',
      'Adaptive Alerts': 'Adaptive Warnungen',
      'Adaptive Setup': 'Adaptives Setup',
      'Add': 'Hinzufügen',
      'Add coach seat': 'Trainerplatz hinzufügen',
      'Add ingredients with an exact amount so this can be logged fast later.':
          'Füge Zutaten mit exakter Menge hinzu, damit du das später schnell erfassen kannst.',
      'Add package lane': 'Paketspur hinzufügen',
      'Advanced command signals': 'Erweiterte Kommandosignale',
      'Aero & Running Economy': 'Aerodynamik & Laufökonomie',
      'Alert Routing': 'Alarm-Routing',
      'Alfa-motoneurony': 'Alpha-Motoneurone',
      'All types': 'Alle Typen',
      'Athlete Card': 'Athletenkarte',
      'Athlete Profile': 'Athletenprofil',
      'Athlete card sharing was dismissed.':
          'Das Teilen der Athletenkarte wurde abgebrochen.',
      'Autopilot Day': 'Autopilot-Tag',
      'Away for ': 'Abwesend für ',
      'BACKGROUND SYNC QUEUE MONITOR':
          'MONITOR DER HINTERGRUND-SYNC-WARTESCHLANGE',
      'BANISTER TAPER & SUPERCOMPENSATION MODEL':
          'BANISTER-TAPER- & SUPERKOMPENSATIONSMODELL',
      'BENEFIT PRO ATLETA: ': 'VORTEIL FÜR ATHLETEN: ',
      'BIO-AURA VYVEZENA DO MATRICE!': 'BIO-AURA IN DIE MATRIX EXPORTIERT!',
      'BPM': 'BPM',
      'Back to newsroom': 'Zurück zum Newsroom',
      'Bio-XP Progres': 'Bio-XP-Fortschritt',
      'Breakfasts, snacks, lunches, dinners, buchty and workout meals with filters, ingredients, steps and 1-serving Library saves.':
          'Frühstück, Snacks, Mittagessen, Abendessen, Buchty und Trainingsmahlzeiten mit Filtern, Zutaten, Schritten und dem Speichern einzelner Portionen in der Bibliothek.',
      'Build meals that are actually good.':
          'Stell Mahlzeiten zusammen, die wirklich gut sind.',
      'Build your own operating system': 'Bau dir dein eigenes Betriebssystem',
      'C:F RATIO:': 'C:F-VERHÄLTNIS:',
      'CALCULATED COMPARISON': 'BERECHNETER VERGLEICH',
      'CALIBRATE SWEAT RATE': 'SCHWEISSRATE KALIBRIEREN',
      'CARBON': 'CARBON',
      'CGM disconnected': 'CGM getrennt',
      'CLEARANCE p62:': 'p62-CLEARANCE:',
      'CLOSE': 'SCHLIESSEN',
      'CNS DIAGNOSTIKA NEUROLOGA (CZ)': 'ZNS-DIAGNOSTIK DES NEUROLOGEN (CZ)',
      'CNS OBNOVA': 'ZNS-ERHOLUNG',
      'CNS: ': 'ZNS: ',
      'CO Z TOHO PLYNE': 'WAS DARAUS FOLGT',
      'COACH': 'COACH',
      'COACH ANALYSIS': 'COACH-ANALYSE',
      'COACH FEEDBACK': 'COACH-FEEDBACK',
      'COLOR DOPPLER:': 'FARBDOPPLER:',
      'COMMAND CENTER': 'KOMMANDOZENTRALE',
      'COMPETITION TYPE': 'WETTKAMPFTYP',
      'COPY & SHARE': 'KOPIEREN & TEILEN',
      'CORE SYSTEM CONNECTIVITY': 'KONNEKTIVITÄT DES KERNSYSTEMS',
      'CORE: ': 'CORE: ',
      'CREATE YOUR ATHLETE': 'ERSTELLE DEINEN ATHLETEN',
      'CRIT': 'CRIT',
      'CROSSOVER POINT: TUKY vs. SACHARIDY':
          'CROSSOVER POINT: FETTE vs. KOHLENHYDRATE',
      'CYBER DECK: SYSTEM HEALTH': 'CYBER DECK: SYSTEMZUSTAND',
      'CYTOSOL [Ca²⁺]:': 'ZYTOSOL [Ca²⁺]:',
      'Career Summary': 'Karriereübersicht',
      'Cena': 'Preis',
      'Cena kompletu': 'Preis des Sets',
      'Cena upgradu budovy': 'Preis für Gebäude-Upgrade',
      'Challenge Control Center': 'Steuerzentrale für Challenges',
      'Challenge Wall': 'Wand der Herausforderungen',
      'Challenges that steer behaviour, not just celebrate it.':
          'Challenges, die Verhalten steuern, statt es nur zu feiern.',
      'Choose Training': 'Training wählen',
      'Choose a sensor path. This app uses CGM as a trust multiplier for meal decoding, not just as another raw graph.':
          'Wähle einen Sensorpfad. Diese App nutzt CGM als Vertrauensmultiplikator beim Entschlüsseln von Mahlzeiten, nicht als weiteren Rohdatengraphen.',
      'Choose not only the move, but the right force behind it.':
          'Wähle nicht nur die Bewegung, sondern auch die richtige Kraft dahinter.',
      'Choose the refresh path most likely to still look smart after the next real signal arrives.':
          'Wähle den Aktualisierungspfad, der auch nach dem nächsten echten Signal noch klug wirkt.',
      'Choose the right alert force, not just the right alert topic.':
          'Wähle die richtige Stärke der Benachrichtigung, nicht nur das richtige Thema.',
      'Choose the right move only when the timing has earned it.':
          'Wähle den richtigen Zug erst, wenn das Timing es verdient hat.',
      'Clear': 'Löschen',
      'Close': 'Schließen',
      'Co-Runner (3D)': 'Mitläufer (3D)',
      'Coach': 'Coach',
      'Coach Ops Command': 'Coach-Einsatzzentrale',
      'Coach operations with real signal behind it.':
          'Trainerbetrieb mit echtem Signal dahinter.',
      'Coach picks': 'Trainerauswahl',
      'Recommended workouts for current phase':
          'Empfohlene Workouts für die aktuelle Phase',
      'Workout detail': 'Trainingsdetails',
      'WORKOUT PROFILE': 'Workout-Profil',
      'Intervals & Recovery': 'Intervalle & Erholung',
      'Threshold Tempo': 'Schwellen-Tempo',
      'Aerobic Base': 'Aerobe Basis',
      'Full Session': 'Gesamtes Workout',
      'Active recovery': 'Aktive Erholung',
      'Steady base': 'Gleichmäßige Basis',
      'Speed & intervals': 'Tempo & Intervalle',
      'Trails & mixed': 'Trails & Vielfalt',
      'Coach rebuilt the week from your availability and data.':
          'Der Coach hat die Woche aus deiner Verfügbarkeit und deinen Daten neu aufgebaut.',
      'Command Deck': 'Kommandobrücke',
      'Command Deck unavailable': 'Command Deck nicht verfügbar',
      'Commerce Command': 'Handelszentrale',
      'Commerce driven by outcomes, not billing noise.':
          'Handel, der von Ergebnissen getrieben wird, nicht von Abrechnungslärm.',
      'Commitment loop reset.': 'Commitment-Loop zurückgesetzt.',
      'Community Command Center': 'Community-Kommandozentrale',
      'Complete and close': 'Abschließen und schließen',
      'Completion Loop': 'Abschlussschleife',
      'Confidence Envelope': 'Konfidenzband',
      'Confidence Preservation Planner':
          'Planer zum Erhalt des Selbstvertrauens',
      'Confidence Recovery ETA':
          'Voraussichtliche Wiederherstellung der Konfidenz',
      'Configure 100 lifestyle, terrain, prehab, and nutrition variables driving the AI engine.':
          'Konfiguriere 100 Variablen zu Lebensstil, Gelände, Prehab und Ernährung, die die AI-Engine antreiben.',
      'Connect CGM layer': 'CGM-Layer verbinden',
      'Connections are not enough. Decision quality is the goal.':
          'Verbindungen reichen nicht. Das Ziel ist Entscheidungsqualität.',
      'Content that knows when it matters.':
          'Inhalte, die wissen, wann sie zählen.',
      'Counterfactual Coach': 'Kontrafaktischer Coach',
      'Create a mission with its own target, social pressure, and consistency rule.':
          'Erstelle eine Mission mit eigenem Ziel, sozialem Druck und Konsistenzregel.',
      'Create custom habit': 'Eigene Gewohnheit erstellen',
      'Create lane': 'Spur erstellen',
      'Create offer lane': 'Angebotsspur erstellen',
      'Create seat': 'Platz anlegen',
      'Crossover Point (AeT)': 'Crossover-Punkt (AeT)',
      'Current streak': 'Aktuelle Serie',
      'Custom habits let you turn coaching process into product: sunlight, caffeine cutoff, protein feedings, rehab work, breathwork, or any repeatable behaviour that moves outcomes.':
          'Eigene Gewohnheiten machen aus dem Coaching-Prozess ein Produkt: Sonnenlicht, Koffein-Deadline, Protein-Gaben, Reha-Arbeit, Atemübungen oder jedes wiederholbare Verhalten, das Ergebnisse bewegt.',
      'Customize': 'Anpassen',
      'Cyber-RPG Nexus': 'Cyber-RPG Nexus',
      'DEFAULT': 'STANDARD',
      'DEKOMPRESE / KONEC': 'DEKOMPRESSION / ENDE',
      'DEMETYLACE PGC-1α:': 'DEMETHYLIERUNG PGC-1α:',
      'DETEKCE HYPERVENTILACE (RESPIRATION RATE)':
          'ERKENNUNG VON HYPERVENTILATION (ATEMFREQUENZ)',
      'DNES': 'HEUTE',
      'DOBA KONTAKTU (L/R GCT)': 'KONTAKTZEIT (L/R GCT)',
      'DRAG ROTUJE (3D) • PINCH ZOOM • INERCIE':
          'ZIEHEN ROTIERT (3D) • PINCH ZOOM • TRÄGHEIT',
      'Daily Tags And Notes': 'Tägliche Tags und Notizen',
      'Daily cockpit': 'Tages-Cockpit',
      'Daily context saved': 'Täglicher Kontext gespeichert',
      'Daily recovery check-in': 'Täglicher Regenerations-Check',
      'Daily reward ladder': 'Tägliche Belohnungsleiter',
      'Data Truth': 'Datenwahrheit',
      'Decide when waiting is smarter than refreshing right away.':
          'Entscheide, wann Warten klüger ist als sofortiges Aktualisieren.',
      'Decision Validity Horizon': 'Gültigkeitshorizont der Entscheidung',
      'Delete': 'Löschen',
      'Den 1': 'Tag 1',
      'Den 3': 'Tag 3',
      'Den 5 (Dnes)': 'Tag 5 (Heute)',
      'Den adaptace': 'Anpassungstag',
      'Details': 'Details',
      'Device Signal Command': 'Gerätesignal-Steuerung',
      'Doba opory na zemi': 'Bodenkontaktzeit',
      'Domov (0h)': 'Zuhause (0h)',
      'Done': 'Fertig',
      'Draft suggested ticket': 'Vorgeschlagenes Ticket entwerfen',
      'Drafting should feel like a return-worthy game loop, not just a tiny control buried inside athletics.':
          'Das Drafting soll sich wie eine Spielschleife anfühlen, zu der man zurückkehren will, und nicht wie ein winziges Bedienelement, das in der Leichtathletik vergraben ist.',
      'Drill Sergeant': 'Ausbilder',
      'EEG Neuro-Feedback': 'EEG-Neurofeedback',
      'EHL / Tibialis ant.': 'EHL / Tibialis ant.',
      'ENZYM LOX:': 'ENZYM LOX:',
      'EPO STIMULACE': 'EPO-STIMULATION',
      'EXCHANGES TIMING': 'WECHSEL-TIMING',
      'EXERGAMING & AUDIO ADVENTURE': 'EXERGAMING & AUDIO-ABENTEUER',
      'EXPRESE': 'EXPRESSION',
      'EXPRESE UCP-1:': 'UCP-1-EXPRESSION:',
      'Eat now': 'Jetzt essen',
      'Edit': 'Bearbeiten',
      'Edit card details': 'Kartendetails bearbeiten',
      'Elite retention': 'Elite-Retention',
      'Enter your athlete name to continue':
          'Gib den Namen deines Athleten ein, um fortzufahren',
      'Enter your result to auto-calculate Scientific 5-Zones.':
          'Gib dein Ergebnis ein, um die wissenschaftlichen 5 Zonen automatisch zu berechnen.',
      'Estimated VDOT Score': 'Geschätzter VDOT-Wert',
      'Event Hub': 'Event-Hub',
      'Every command layer, one decision surface.':
          'Jede Kommandoebene, eine Entscheidungsfläche.',
      'Every serious number should point back to real synced signal.':
          'Jede ernst gemeinte Zahl sollte auf ein echtes, synchronisiertes Signal zurückverweisen.',
      'Execution Dose': 'Ausführungsdosis',
      'Execution runway': 'Umsetzungsspielraum',
      'Experiment Sprint': 'Experiment-Sprint',
      'Experiment sprint started. Keep it clean and measurable.':
          'Experiment-Sprint gestartet. Halte ihn sauber und messbar.',
      'Explore the architecture and dependencies of Runcyra\\\'s 112+ modules.':
          'Erkunde die Architektur und die Abhängigkeiten der über 112 Module von Runcyra.',
      'Export week to calendar': 'Woche in den Kalender exportieren',
      'Extenze palce a nohy': 'Zehen- und Fußextension',
      'FAK FOSFORYLACE:': 'FAK-PHOSPHORYLIERUNG:',
      'FAN REACTION': 'FAN-REAKTION',
      'FEATURE POPULARITY (ACCESS COUNT)':
          'BELIEBTHEIT DER FUNKTIONEN (ZUGRIFFE)',
      'FINISH & ATTACH': 'ABSCHLIESSEN & ANHÄNGEN',
      'FINISH PLANE (100.000m)': 'ZIELEBENE (100.000m)',
      'FLOW INDEX': 'FLOW-INDEX',
      'FLOW STATE NEURO-PACING (MUSE EEG LINK)':
          'NEURO-PACING IM FLOW-ZUSTAND (MUSE EEG LINK)',
      'FLUX SLC6A8:': 'FLUSS SLC6A8:',
      'FOCUS BODY': 'FOKUS KÖRPER',
      'FOSFOKREATIN (PCr):': 'PHOSPHOKREATIN (PCr):',
      'FUSION %': 'FUSION %',
      'Fallback Mode Orchestrator': 'Orchestrator für den Fallback-Modus',
      'Fantasy Athletics': 'Fantasy-Leichtathletik',
      'FatMax maximum:': 'FatMax-Maximum:',
      'Featured first': 'Empfohlene zuerst',
      'Featured lesson': 'Empfohlene Lektion',
      'First-week focus': 'Fokus der ersten Woche',
      'Fitness Cookbook': 'Fitness-Kochbuch',
      'Forecast Command': 'Prognose-Kommandozentrale',
      'Forge a challenge': 'Herausforderung schmieden',
      'Forma (TSB)': 'Form (TSB)',
      'Forms that turn into priority, not paperwork.':
          'Formulare, die zu Prioritäten werden, nicht zu Papierkram.',
      'Formula: Max HR = 220 - Age is just an estimate. For accurate zones, do a max HR test.':
          'Formel: max. HF = 220 - Alter ist nur eine Schätzung. Für genaue Zonen mach einen Test der maximalen Herzfrequenz.',
      'Free XP': 'Freie XP',
      'GEMINI COACH DIAGNOSTIKA (CZ)': 'GEMINI COACH DIAGNOSE (CZ)',
      'GET COINY': 'COINS HOLEN',
      'GLUT4 SENZITIVITA:': 'GLUT4-SENSITIVITÄT:',
      'GLYK: ': 'GLYK: ',
      'GLYKOGEN': 'GLYKOGEN',
      'GPS Route & Elevation Tracker': 'GPS-Routen- und Höhen-Tracker',
      'Game': 'Spiel',
      'Garmin (Multi-Band GNSS)': 'Garmin (Multiband-GNSS)',
      'Glance first': 'Erst der Überblick',
      'Glucose Command Center': 'Glukose & Stoffwechsel',
      'Glucose checkpoint added': 'Glukose-Checkpoint hinzugefügt',
      'Glucose without the dumb graph problem.':
          'Glukose ohne das Problem dummer Diagramme.',
      'Guild Pevnost 3D': 'Gildenfestung 3D',
      'HEALTH SCORE': 'GESUNDHEITS-SCORE',
      'HISTORICAL PROGRESS ESTIMATES': 'HISTORISCHE FORTSCHRITTSSCHÄTZUNGEN',
      'HISTORIE POBYTU V HYPOXII': 'VERLAUF DER HYPOXIE-EXPOSITION',
      'HISTORIE STABILITY CHROMATIDY': 'STABILITÄTSVERLAUF DER CHROMATIDE',
      'HLASITOST:': 'LAUTSTÄRKE:',
      'HOTOVO': 'FERTIG',
      'HYPOXIE 🚨': 'HYPOXIE 🚨',
      'Habit completion': 'Erfüllung der Gewohnheiten',
      'Habits & Check-ins Command': 'Zentrale für Gewohnheiten & Check-ins',
      'Head Coach': 'Cheftrainer',
      'Health Records Vault': 'Tresor für Gesundheitsdaten',
      'Healthy': 'Gesund',
      'Here\\\'s what happened': 'Das ist passiert',
      'High': 'Hoch',
      'Hladina adaptace plazmy': 'Plasma-Adaptationsniveau',
      'Hustota potu': 'Schweißdichte',
      'Hydratace & Osmolalita': 'Hydratation & Osmolalität',
      'Hydration': 'Hydration',
      'Hydration liters': 'Flüssigkeit in Litern',
      'H⁺ akumulace v cytosolu': 'H⁺-Akkumulation im Zytosol',
      'I-strip / Y-strip aplikace': 'Anlage von I-Strip / Y-Strip',
      'IAP VALSALVA:': 'IAP VALSALVA:',
      'INCOMING': 'EINGEHEND',
      'INDEX AKLIMATIZACE': 'AKKLIMATISATIONSINDEX',
      'INDEX OSMOLALITY KRVE': 'INDEX DER BLUTOSMOLALITÄT',
      'INDEX VAZODILATACE (93)': 'VASODILATATIONSINDEX (93)',
      'INJURY RISK': 'VERLETZUNGSRISIKO',
      'INTEGRIN α7β1:': 'INTEGRIN α7β1:',
      'Import route from file': 'Route aus Datei importieren',
      'Index sweat rate': 'Index der Schweißrate',
      'Inhibice: 14%': 'Hemmung: 14%',
      'Inspect feature popularity, live latency budgets, and health scores.':
          'Sieh dir Feature-Beliebtheit, Live-Latenzbudgets und Health-Scores an.',
      'Install Health Connect': 'Health Connect installieren',
      'Intervention Memory': 'Interventionsgedächtnis',
      'Intervention Queue': 'Interventionswarteschlange',
      'JET LAG EXPEDITED RECOVERY SCHEDULE':
          'BESCHLEUNIGTER ERHOLUNGSPLAN BEI JETLAG',
      'KALIBRACE SIMULACE': 'SIMULATIONSKALIBRIERUNG',
      'KATEGORIE CVIKU:': 'ÜBUNGSKATEGORIE:',
      'KOLAGEN I / III:': 'KOLLAGEN I / III:',
      'KOMPLET': 'BUNDLE',
      'KOMPLETACE ULIC (CITYSTRIDES)': 'STRASSEN-KOMPLETTIERUNG (CITYSTRIDES)',
      'KONCENTRACE HYALURONANU:': 'HYALURONAN-KONZENTRATION:',
      'KONEC': 'ENDE',
      'KONSOLIDOVAT A OBSADIT SEKTOR (CLAIM)':
          'SEKTOR KONSOLIDIEREN UND BESETZEN (CLAIM)',
      'KREBS LINEAR': 'KREBS LINEAR',
      'KRYSTALY': 'KRISTALLE',
      'KYBER-VLCI NA DOSAH!': 'CYBER-WÖLFE IN REICHWEITE!',
      'Kakao (Focus)': 'Kakao (Focus)',
      'Kaliper B-mode sonografie': 'Kaliper und B-Mode-Sonografie',
      'Kapacita translace': 'Translationskapazität',
      'Know how long the current recommendation stays honest before it expires.':
          'Erfahre, wie lange die aktuelle Empfehlung gültig bleibt, bevor sie verfällt.',
      'Kondice (CTL)': 'Fitness (CTL)',
      'Koupit': 'Kaufen',
      'Koupit komplet': 'Bundle kaufen',
      'Kurkuma (Shield)': 'Kurkuma (Shield)',
      'L/R BALANC DOPADU': 'L/R AUFPRALLBALANCE',
      'L4-L5 TLAK (IDP):': 'L4-L5 DRUCK (IDP):',
      'LAKTO-KYBER DRAGO': 'LAKTO-KYBER DRAGO',
      'LET\\\'S GO': 'LOS GEHT\'S',
      'LIVE API TRACING BUFFER (CIRCULAR LOG)':
          'LIVE-API-TRACING-PUFFER (RINGLOG)',
      'LIVE INTELLIGENCE LOG': 'LIVE-ANALYSEPROTOKOLL',
      'LIVE KINETIKA': 'LIVE-KINETIK',
      'LIVE LATENCY VS PERFORMANCE BUDGETS':
          'LIVE-LATENZ VS. PERFORMANCE-BUDGETS',
      'LIVE MUSCLE OXYGEN & 3D pacing TELEMETRY':
          'LIVE-MUSKELSAUERSTOFF & 3D pacing TELEMETRIE',
      'LIVE PODOSKOP': 'LIVE-PODOSKOP',
      'LIVE SARKOMERA (60 FPS)': 'LIVE-SARKOMER (60 FPS)',
      'LIVE TELEMETRIE KLANU (EKG PULSY)':
          'LIVE-TELEMETRIE DES CLANS (EKG-PULSE)',
      'LIVE TERMOGRAFIE': 'LIVE-THERMOGRAFIE',
      'LIVE TRANSKRIPTOM': 'LIVE-TRANSKRIPTOM',
      'LIVE rPPG FACE MESH': 'LIVE rPPG FACE MESH',
      'LOCKED': 'GESPERRT',
      'LOCUS OK': 'LOCUS OK',
      'Lab panel added to Health Records Vault':
          'Laborpanel zum Tresor der Gesundheitsakten hinzugefügt',
      'Latest first': 'Neueste zuerst',
      'Launch forged challenge': 'Geschmiedete Challenge starten',
      'Launch intake': 'Aufnahme starten',
      'Leaderboard #3': 'Bestenliste #3',
      'Leaderboard #4': 'Rangliste #4',
      'Lesson board': 'Lektionsübersicht',
      'Library connection': 'Verbindung zur Bibliothek',
      'Limited mode': 'Eingeschränkter Modus',
      'Live Glassmorphic Editor': 'Live-Glassmorphic-Editor',
      'Live Race Companion': 'Live-Rennbegleiter',
      'Log Glucose Value': 'Glukosewert erfassen',
      'Low': 'Niedrig',
      'MAPA GENOMU': 'GENOMKARTE',
      'MENSTRUAL & HORMONE-DRIVEN LOAD ADJUSTER':
          'LASTANPASSUNG NACH ZYKLUS & HORMONEN',
      'MEP AMPLITUDA (M1):': 'MEP-AMPLITUDE (M1):',
      'METATARZY I-V:': 'METATARSALIA I-V:',
      'METODIKA PRO TAPER:': 'METHODIK FÜR DAS TAPERING:',
      'MITOCHONDRIAL RESPIRATORY EXCHANGE RATIO':
          'MITOCHONDRIALER RESPIRATORISCHER QUOTIENT',
      'MOJE KONTROLA: 48%': 'MEINE KONTROLLE: 48%',
      'MOJE STAMINA BODY': 'MEINE AUSDAUERPUNKTE',
      'MOMENT HYBNOSTI (L):': 'DREHIMPULS (L):',
      'MYGROWTH AKADEMIE': 'MYGROWTH AKADEMIE',
      'Maca (Power)': 'Maca (Kraft)',
      'Manual glucose checkpoint added':
          'Manueller Glukose-Checkpoint hinzugefügt',
      'Mark complete': 'Als erledigt markieren',
      'Mark reviewed': 'Als geprüft markieren',
      'Matcha (Speed)': 'Matcha (Geschwindigkeit)',
      'Mechanotransdukce tahu': 'Mechanotransduktion von Zug',
      'Meet signal board': 'Signaltafel des Wettkampfs',
      'Mud and dirt splatters from tartan shoes accumulate dynamically in real time on the athlete uniform kit and skin. Heavy splattering indicates a wet, high-effort race.':
          'Schlamm- und Schmutzspritzer von den Spikes auf der Tartanbahn sammeln sich in Echtzeit dynamisch auf Trikot und Haut des Athleten an. Starke Verschmutzung steht für ein nasses Rennen mit vollem Einsatz.',
      'NASAZENO': 'AUSGERÜSTET',
      'NEURO-KOKTEJL': 'NEURO-COCKTAIL',
      'NEUROTRANSMITTER SYNAPTIC DYNAMICS':
          'SYNAPTISCHE DYNAMIK DER NEUROTRANSMITTER',
      'NOW': 'JETZT',
      'NUCLEUS VODA:': 'NUKLEUS WASSER:',
      'Nad prahem LT2 (4.0)': 'Über der LT2-Schwelle (4.0)',
      'Next best moves': 'Nächste beste Schritte',
      'Next reward': 'Nächste Belohnung',
      'No POST request traces captured in circular buffer yet.':
          'Im Ringpuffer wurden noch keine POST-Request-Traces erfasst.',
      'No background sync jobs registered yet.':
          'Es sind noch keine Hintergrund-Synchronisierungsaufgaben registriert.',
      'No data': 'Keine Daten',
      'No data yet': 'Noch keine Daten',
      'No feature access events recorded yet.':
          'Bisher wurden keine Feature-Zugriffsereignisse aufgezeichnet.',
      'No new coaching insights at this moment. Continue your current routine!':
          'Im Moment keine neuen Coaching-Erkenntnisse. Mach mit deiner aktuellen Routine weiter!',
      'Not enough quality running data yet. VO2max is now estimated mainly from your strongest usable efforts, so easy recovery runs should not drag the value down as much.':
          'Noch nicht genug hochwertige Laufdaten. VO2max wird jetzt vor allem aus deinen stärksten verwertbaren Einheiten geschätzt, sodass lockere Regenerationsläufe den Wert weniger stark nach unten ziehen sollten.',
      'Not just checkboxes. Each habit keeps a target, streak, and weekly consistency so execution is obvious at a glance.':
          'Nicht nur Häkchen. Jede Gewohnheit behält ein Ziel, eine Serie und die wöchentliche Konsistenz – so ist die Umsetzung auf einen Blick klar.',
      'Nutrition Lead': 'Ernährungsleitung',
      'Nutrition Overview': 'Ernährungsübersicht',
      'O Shoewise Planneru': 'Über den Shoewise Planner',
      'OBRAT LC3-II:': 'UMSATZ LC3-II:',
      'ODEMKNOUT': 'FREISCHALTEN',
      'ODKAZ NA PERK': 'LINK ZUM PERK',
      'ODKAZ NA REGENERACI': 'VERWEIS AUF REGENERATION',
      'OFFICIAL TV GRIT & WEAR TELEMETRY':
          'OFFIZIELLE TV-TELEMETRIE: BISS & VERSCHLEISS',
      'OFFICIAL TV PHOTO FINISH TIMING': 'OFFIZIELLE TV-ZIELFOTO-ZEITMESSUNG',
      'OSMOPROTEKCE:': 'OSMOPROTEKTION:',
      'OUTGOING': 'AUSGEHEND',
      'OVERLAY KARTA VYVEZENA!': 'OVERLAY-KARTE EXPORTIERT!',
      'Open Fantasy Athletics': 'Fantasy Athletics öffnen',
      'Open World Athletics profile': 'World Athletics-Profil öffnen',
      'Open app settings': 'App-Einstellungen öffnen',
      'Open game shop': 'Spielshop öffnen',
      'Open ready-made breakfasts, lunches, dinners, desserts and 1-serving library saves.':
          'Öffne fertige Frühstücke, Mittagessen, Abendessen, Desserts und in der Bibliothek gespeicherte Ein-Portions-Rezepte.',
      'Open resource': 'Ressource öffnen',
      'Open the lab and health vault so recovery decisions can lean on longer-horizon biological context, not only today\\\'s live device signals.':
          'Öffne das Labor und den Gesundheitstresor, damit Regenerationsentscheidungen auf längerfristigem biologischem Kontext beruhen und nicht nur auf den heutigen Live-Signalen der Geräte.',
      'Operating modes that make the next day executable.':
          'Betriebsmodi, die den nächsten Tag umsetzbar machen.',
      'Osmolarita 285 mOsm/kg': 'Osmolarität 285 mOsm/kg',
      'Outcome Timeline': 'Ergebnis-Zeitleiste',
      'PALEC (Hallux):': 'GROSSE ZEHE (Hallux):',
      'PATA (Heel strike):': 'FERSE (Heel strike):',
      'PAUSE': 'PAUSE',
      'PENALIZACE VO2 MAX': 'ABZUG VO2 MAX',
      'PHOTONIC BIOMODULATOR': 'PHOTONISCHER BIOMODULATOR',
      'PINK1/PARKIN:': 'PINK1/PARKIN:',
      'PLACE': 'PLATZ',
      'PLNIT': 'AUFFÜLLEN',
      'PNN DIGECE (MMP-9):': 'PNN-VERDAUUNG (MMP-9):',
      'POSTGRES DATA METRICS': 'POSTGRES-DATENMETRIKEN',
      'POSUN MDF SPEKTRA:': 'MDF-SPEKTRUMVERSCHIEBUNG:',
      'POTVRDIT PROTOKOL': 'PROTOKOLL BESTÄTIGEN',
      'PRAHA STROMOVKA LOOP': 'PRAHA STROMOVKA RUNDE',
      'PREVIEW OVERLAY (INSTAGRAM STORY 9:16)':
          'VORSCHAU-OVERLAY (INSTAGRAM STORY 9:16)',
      'PRO': 'PRO',
      'PRODUCT INTEL & METRICS': 'PRODUKTDATEN & METRIKEN',
      'PRODUKCE MOKU (CSF):': 'LIQUORPRODUKTION (CSF):',
      'PRONACE A DEVIACE CHODIDEL': 'PRONATION UND DEVIATION DER FÜSSE',
      'PUFR KAPACITA (β):': 'PUFFERKAPAZITÄT (β):',
      'PUSH LIVE ACTIVITY TO OS': 'LIVE ACTIVITY AN DAS OS SENDEN',
      'Pacing Zone': 'Pacing-Zone',
      'Per serving': 'Pro Portion',
      'Performance Lab': 'Performance-Labor',
      'Physio Rehab': 'Physiotherapie',
      'Pick breakfast, snack, lunch, dinner, dessert or workout meals, narrow it down by goal and time, then save 1 serving straight to Library.':
          'Wähle Frühstück, Snack, Mittagessen, Abendessen, Dessert oder Trainingsmahlzeiten, filtere nach Ziel und Zeit und speichere 1 Portion direkt in die Bibliothek.',
      'Pinned': 'Angepinnt',
      'Plan Commitment': 'Verpflichtung zum Plan',
      'Plan Export': 'Plan-Export',
      'Plan acknowledged. The follow-through loop is now live.':
          'Plan bestätigt. Die Follow-through-Schleife läuft jetzt.',
      'Plan copied to clipboard.': 'Plan in die Zwischenablage kopiert.',
      'Platform / Layout': 'Plattform / Layout',
      'Please enter a valid reading': 'Bitte gib einen gültigen Wert ein',
      'Post-workout': 'Nach dem Training',
      'Power-stroke aktivita': 'Power-Stroke-Aktivität',
      'Prague Speedstars': 'Prague Speedstars',
      'Prah LT2: 4.0 mmol/L': 'LT2-Schwelle: 4.0 mmol/L',
      'Pre-built logic for the days that usually go sideways.':
          'Vorgefertigte Logik für die Tage, die normalerweise schiefgehen.',
      'Pre-workout': 'Vor dem Training',
      'Preload the day before friction gets a vote.':
          'Bereite den Tag vor, bevor die Reibung mitreden darf.',
      'Preload the week before randomness writes it for you.':
          'Lade die Woche vor, bevor der Zufall sie für dich schreibt.',
      'Pressure Relief Proof': 'Nachweis der Druckentlastung',
      'Prevence desenzitizace': 'Desensibilisierungsprävention',
      'Price whether the refresh is worth doing now, not just possible.':
          'Bewerte, ob die Auffrischung jetzt den Aufwand wert ist, nicht nur, ob sie möglich ist.',
      'Protect first': 'Zuerst schützen',
      'Protect strong decision confidence before it starts slipping.':
          'Schütze deine hohe Entscheidungssicherheit, bevor sie zu bröckeln beginnt.',
      'Protein days': 'Protein-Tage',
      'Protocol Command': 'Protokoll-Kommando',
      'Protocol activated.': 'Protokoll aktiviert.',
      'Prove the intervention closed, then prove pressure moved.':
          'Beleg, dass die Intervention abgeschlossen ist, und dann, dass sich der Druck bewegt hat.',
      'Prove the whole system is unloading, not just one lucky metric.':
          'Belege, dass sich das gesamte System entlastet, nicht nur eine zufällig günstige Kennzahl.',
      'Push payload': 'Payload senden',
      'QUADRICEPS DUAL SYNC (91)': 'QUADRIZEPS DUAL-SYNC (91)',
      'RECOMMENDED NEXT STEPS': 'EMPFOHLENE NÄCHSTE SCHRITTE',
      'RECOVERY TREND': 'REGENERATIONSTREND',
      'REGENERACE': 'REGENERATION',
      'REHABILITACE / PREVENCE:': 'REHABILITATION / PRÄVENTION:',
      'REQUIREMENTS': 'ANFORDERUNGEN',
      'RESET KAMERY': 'KAMERA ZURÜCKSETZEN',
      'RESET POHLEDU': 'ANSICHT ZURÜCKSETZEN',
      'RESUME': 'FORTSETZEN',
      'REWARDS': 'BELOHNUNGEN',
      'RIVALS': 'RIVALEN',
      'RUNCYRA': 'RUNCYRA',
      'RUNCYRA PRO': 'RUNCYRA PRO',
      'RUNCYRA SPOTLIGHT': 'RUNCYRA SPOTLIGHT',
      'RUNCYRA TODAY': 'RUNCYRA HEUTE',
      'RYCHLOST DEOXYGENACE:': 'DEOXYGENIERUNGSRATE:',
      'RYCHLOST MFCV:': 'MFCV-GESCHWINDIGKEIT:',
      'Raise an alert only when the data and context really justify it.':
          'Löse eine Warnung nur aus, wenn Daten und Kontext das wirklich rechtfertigen.',
      'Rank the next move by leverage, not by noise.':
          'Priorisiere den nächsten Schritt nach Wirkung, nicht nach Lärm.',
      'Rank the signals before they get a vote in the decision.':
          'Ordne die Signale nach Gewicht, bevor sie in der Entscheidung mitreden.',
      'Rankings': 'Ranglisten',
      'Record route live with GPS': 'Route live mit GPS aufzeichnen',
      'Recovery Budget': 'Regenerationsbudget',
      'Recovery Center': 'Regenerationszentrum',
      'Recovery Dashboard': 'Regenerations-Dashboard',
      'Recovery check-in saved.': 'Recovery-Check-in gespeichert.',
      'Refresh signal map': 'Signalkarte aktualisieren',
      'Refresh the right decision layers in the right order after a real trigger fires.':
          'Aktualisiere die richtigen Entscheidungsebenen in der richtigen Reihenfolge, wenn ein echter Auslöser eintritt.',
      'Rekalibrovat': 'Neu kalibrieren',
      'Relaxace myofibril': 'Relaxation der Myofibrillen',
      'Remember what repeatedly reduced pressure, not just what looked smart once.':
          'Merke dir, was den Druck wiederholt gesenkt hat, nicht nur, was einmal klug aussah.',
      'Remodelace perimyzia': 'Umbau des Perimysiums',
      'Remove': 'Entfernen',
      'Remove ticket': 'Ticket entfernen',
      'Replaying API Request...': 'API-Anfrage wird erneut gesendet...',
      'Reset commitment loop': 'Commitment-Schleife zurücksetzen',
      'Resource Vault Command': 'Ressourcen-Tresor-Steuerung',
      'Result copied to clipboard — paste anywhere to share!':
          'Ergebnis in die Zwischenablage kopiert — überall einfügen und teilen!',
      'Revalidation Cascade': 'Revalidierungskaskade',
      'Revalidation Deferral': 'Aufschub der Revalidierung',
      'Revalidation ROI': 'Revalidierungs-ROI',
      'Revalidation Regret Minimizer': 'Regret-Minimierer für Revalidierung',
      'Review Inbox Command': 'Posteingang prüfen',
      'Review health records': 'Gesundheitsakte durchsehen',
      'Rhythm Trainer': 'Rhythmustrainer',
      'Riegel Race Predictions': 'Riegel-Rennprognosen',
      'Route recorded successfully': 'Route erfolgreich aufgezeichnet',
      'Rule Engine': 'Regel-Engine',
      'Run change like a sprint, not like a vague intention.':
          'Führe Veränderung wie einen Sprint durch, nicht wie einen vagen Vorsatz.',
      'RunCyra Academy': 'RunCyra Akademie',
      'Runcyra PLUS': 'Runcyra PLUS',
      'Runcyra PRO': 'Runcyra PRO',
      'SASP TOXICITA': 'SASP-TOXIZITÄT',
      'SATURACE SpO₂:': 'SÄTTIGUNG SpO₂:',
      'SAVE ROUTE': 'ROUTE SPEICHERN',
      'SCANNING GENOME: ': 'GENOM-SCAN: ',
      'SDNN (VARIABILITA)': 'SDNN (VARIABILITÄT)',
      'SEKTOR DOBYT!': 'SEKTOR EROBERT!',
      'SELECT': 'AUSWÄHLEN',
      'SIGN DEAL': 'VERTRAG UNTERSCHREIBEN',
      'SIMULACE RAMP-TESTU VENTILACE PLIC':
          'SIMULATION DES RAMPENTESTS DER LUNGENVENTILATION',
      'SIMULOVAT CVIK': 'ÜBUNG SIMULIEREN',
      'SKEN ALARMU': 'ALARM-SCAN',
      'SKENER ZRANITELNOSTI & PREVENCE (ACWR)':
          'SCANNER FÜR VERLETZUNGSRISIKO & PRÄVENTION (ACWR)',
      'SKIN: ': 'SKIN: ',
      'SMAZAT DNA PROFIL Z LOCKERU': 'DNA-PROFIL AUS DEM LOCKER LÖSCHEN',
      'SOIL MUD SPLATTER': 'SCHLAMMSPRITZER',
      'SOVA': 'EULE',
      'SPEKTROGRAM EXPRESE mRNA': 'SPEKTROGRAMM DER mRNA-EXPRESSION',
      'SPEKTRUM (660nm vs 850nm)': 'SPEKTRUM (660nm vs 850nm)',
      'SPO2 SATURACE & HORIZONT HYPOXIE': 'SPO2-SÄTTIGUNG & HYPOXIE-HORIZONT',
      'SPONSORS': 'SPONSOREN',
      'SPUSTIT VAGUS RESET PROTOKOL': 'VAGUS-RESET-PROTOKOLL STARTEN',
      'START': 'START',
      'START GPS TRACKING': 'GPS-TRACKING STARTEN',
      'STATUS AI AUTOPILOTA': 'STATUS DES KI-AUTOPILOTEN',
      'STATUS DNA CHROMOSOMU': 'DNA-STATUS DES CHROMOSOMS',
      'STATUS: ZEN MISTR': 'STATUS: ZEN-MEISTER',
      'STOP': 'STOPP',
      'STRAIN BUDGET': 'BELASTUNGSBUDGET',
      'STRIDE RECOIL & STIFFNESS': 'SCHRITT-RÜCKFEDERUNG & STEIFIGKEIT',
      'SWEAT SODIUM LOSS & OSMOTIC BALANCE':
          'NATRIUMVERLUST ÜBER SCHWEISS & OSMOTISCHE BALANCE',
      'SYNC RUN RESILIENCY RATIO': 'LAUF-RESILIENZ-RATIO SYNCHRONISIEREN',
      'SYNCHRONIZACE:': 'SYNCHRONISIERUNG:',
      'SYNCHRONIZOVAT GENOM': 'GENOM SYNCHRONISIEREN',
      'SYNERGIE +20%': 'SYNERGIE +20%',
      'Saturace myoglobinu': 'Myoglobin-Sättigung',
      'Save': 'Speichern',
      'Save changes': 'Änderungen speichern',
      'Save habit': 'Gewohnheit speichern',
      'Save surface preset': 'Oberflächen-Preset speichern',
      'Save today\\\'s check-in': 'Heutigen Check-in speichern',
      'Scenario Planner': 'Szenario-Planer',
      'Season Progress': 'Saisonfortschritt',
      'Section': 'Abschnitt',
      'See when a change starts working, not just whether it sounds smart.':
          'Sieh, wann eine Änderung zu wirken beginnt, nicht nur, ob sie klug klingt.',
      'See which blocks are productive fatigue and which are just nervous-system expense.':
          'Sieh, welche Blöcke produktive Ermüdung sind und welche nur das Nervensystem kosten.',
      'Sektor A: Vstup': 'Sektor A: Eingang',
      'Send to calendar': 'An Kalender senden',
      'Send to creator mode': 'An den Creator-Modus senden',
      'Set the direction once so the app can feel like a daily athlete system instead of a generic dashboard.':
          'Lege die Richtung einmal fest, damit sich die App wie ein tägliches Athletensystem anfühlt und nicht wie ein generisches Dashboard.',
      'Seznam.cz': 'Seznam.cz',
      'Share': 'Teilen',
      'Share athlete card': 'Athletenkarte teilen',
      'Share customized PNG': 'Angepasstes PNG teilen',
      'Show how much real recovery room the day still has left.':
          'Zeig, wie viel echten Erholungsspielraum der Tag noch hat.',
      'Show how tight the safe decision boundary really is.':
          'Zeig, wie schmal die sichere Entscheidungsgrenze wirklich ist.',
      'Show when confidence is likely to come back, not just what to do next.':
          'Zeigt, wann dein Selbstvertrauen wahrscheinlich zurückkommt, nicht nur, was als Nächstes zu tun ist.',
      'Show where the day is worth spending strain and where it is too expensive.':
          'Zeigen, wo sich Belastung im Tagesverlauf lohnt und wo sie zu teuer ist.',
      'Show why the chosen move beat the next-best path.':
          'Zeig, warum der gewählte Schritt den zweitbesten Weg geschlagen hat.',
      'Simulate DB Outage (Degraded Mode)':
          'DB-Ausfall simulieren (eingeschränkter Modus)',
      'Sleep Command Center': 'Schlaf & Erholung',
      'Sleep & Circadian Rhythm': 'Schlaf & Zirkadianer Rhythmus',
      'Sleep Architecture': 'Schlafarchitektur',
      'Biomarkers & Lab Records': 'Biomarker & Laborberichte',
      'Health Records': 'Gesundheitsdaten',
      'Starter Lab Panels': 'Starter-Laborprofile',
      'Priority Biomarkers': 'Prioritäts-Biomarker',
      'Biomarker Trends': 'Biomarker-Trends',
      'Circadian Wake Anchor': 'Zirkadianer Weck-Anker',
      'Sleep Metrics': 'Schlafmetriken',
      'Sleep Schedule': 'Schlafplan',
      'Recovery Insights': 'Erholungs-Erkenntnisse',
      'Training Focus': 'Trainingsschwerpunkt',
      'PLANNED SESSIONS': 'GEPLANTE EINHEITEN',
      'ACTIVE DAYS': 'AKTIVE TAGE',
      'Sleep should protect tomorrow, not just explain yesterday.':
          'Schlaf soll das Morgen schützen, nicht nur das Gestern erklären.',
      'Smart Wake Flexibility': 'Flexibilität des Smart-Weckens',
      'Social signal that actually improves behaviour.':
          'Ein soziales Signal, das das Verhalten wirklich verbessert.',
      'Some command layers are temporarily unavailable, so the deck is showing the most reliable surfaces first.':
          'Einige Befehlsebenen sind vorübergehend nicht verfügbar, daher zeigt das Deck zuerst die zuverlässigsten Bereiche.',
      'Sponsor contract has ended — find a new deal!':
          'Sponsorenvertrag ist ausgelaufen — finde einen neuen Deal!',
      'Sports Intelligence': 'Sport-Intelligenz',
      'Sports Scientist': 'Sportwissenschaftler',
      'Stable': 'Stabil',
      'Start My Athlete System': 'Mein Athleten-System starten',
      'Stats History': 'Statistikverlauf',
      'Stats should read like a live performance identity, not a debug panel. This is the shape of the athlete your real training is feeding into.':
          'Statistiken sollen sich wie eine lebendige Leistungsidentität lesen, nicht wie ein Debug-Panel. Das ist die Form des Athleten, in die dein echtes Training einfließt.',
      'Story Export': 'Story-Export',
      'Strain Spend Map': 'Karte des Belastungsverbrauchs',
      'Strava App (Telefon GPS)': 'Strava-App (Telefon-GPS)',
      'Streak': 'Serie',
      'Stress Cost Allocator': 'Stresskosten-Verteiler',
      'Stryd Footpod (Akcelerometr)': 'Stryd Footpod (Beschleunigungsmesser)',
      'Submit to review inbox': 'An den Prüf-Posteingang senden',
      'Suggested ticket': 'Vorgeschlagenes Ticket',
      'Support signals': 'Unterstützende Signale',
      'Surface payload bridge': 'Payload-Bridge anzeigen',
      'Surfaces that show the right thing first.':
          'Oberflächen, die zuerst das Richtige zeigen.',
      'Swipe through the workouts the coach thinks matter most right now.':
          'Wisch dich durch die Workouts, die der Coach gerade für am wichtigsten hält.',
      'Symptomy a pocity': 'Symptome und Empfindungen',
      'Synchronizace Live Activity s OS...':
          'Live Activity wird mit dem OS synchronisiert...',
      'Syndicate Domination': 'Syndikat-Herrschaft',
      'TEAM RECORD': 'TEAMREKORD',
      'TENASCIN-C / FN:': 'TENASCIN-C / FN:',
      'TITIN TUHOST (k):': 'TITIN-STEIFIGKEIT (k):',
      'TOTAL TIME': 'GESAMTZEIT',
      'TRANSKRIPTY': 'TRANSKRIPTE',
      'TRANSVERSUS TENZE:': 'TRANSVERSUS-SPANNUNG:',
      'TREND GLYKEMIE': 'BLUTZUCKER-TREND',
      'TROPONIN-C VAZBA:': 'TROPONIN-C-BINDUNG:',
      'TYP DOPADU (VOLBA PRO SIMULACI):':
          'AUFPRALLTYP (AUSWAHL FÜR DIE SIMULATION):',
      'Talent Trees': 'Talentbäume',
      'Tap any floating screen node above to preview details.':
          'Tippe oben auf einen schwebenden Screen-Knoten, um Details zu sehen.',
      'Tap anywhere to dismiss': 'Zum Schließen irgendwo tippen',
      'Target': 'Ziel',
      'Test your versatility in the ultimate track & field multi-event competition.':
          'Teste deine Vielseitigkeit im ultimativen Leichtathletik-Mehrkampf.',
      'The Wake Anchor acts as a circadian rhythm stabilizer. By setting a fixed wake-up anchor, you align your body\\\'s biological clock, which stabilizes melatonin release, makes sleep onset easier, and increases sleep efficiency.':
          'Der Wake Anchor wirkt als Stabilisator des zirkadianen Rhythmus. Wenn du einen festen Aufwachanker setzt, richtest du deine innere Uhr aus: Die Melatoninausschüttung stabilisiert sich, das Einschlafen fällt leichter und die Schlafeffizienz steigt.',
      'The academy should turn technique, pacing, fuel timing and recovery into repeatable defaults, not passive reading.':
          'Die Akademie soll Technik, Pacing, Timing der Energiezufuhr und Regeneration in wiederholbare Standards verwandeln, nicht in passive Lektüre.',
      'The companion should keep the last days before the race tight: fewer tabs, clearer cues, and one calmer path into execution.':
          'Der Begleiter soll die letzten Tage vor dem Rennen straff halten: weniger Tabs, klarere Hinweise und ein ruhigerer Weg in die Ausführung.',
      'The following features have recorded 0 events and can be pruned or prioritized for retention campaigns:':
          'Die folgenden Funktionen haben 0 Ereignisse aufgezeichnet und können entfernt oder für Retention-Kampagnen priorisiert werden:',
      'The goal is not more cards. The goal is one readable season arc: target, load, recovery windows and the next pressure point.':
          'Das Ziel sind nicht mehr Karten. Das Ziel ist ein lesbarer Saisonbogen: Ziel, Belastung, Erholungsfenster und der nächste Druckpunkt.',
      'The same improved engine as in activities, but reading your full profile history.':
          'Dieselbe verbesserte Engine wie bei den Aktivitäten, sie liest aber deine gesamte Profilhistorie.',
      'This center should tell you what to do next, not just describe your state.':
          'Diese Zentrale soll dir sagen, was du als Nächstes tun sollst, und nicht nur deinen Zustand beschreiben.',
      'This command layer is intentionally short-form: the resource should be something you can actually use today, not something that lives in backlog guilt.':
          'Diese Kommandoebene ist bewusst kurz gehalten: Die Ressource soll etwas sein, das du heute wirklich nutzen kannst, und nicht etwas, das nur mit schlechtem Gewissen im Backlog liegt.',
      'This hub is stronger than a normal badge page because it shows active runway, momentum, and the next unlock path across training, nutrition, and habits at the same time.':
          'Dieser Hub ist stärker als eine normale Abzeichen-Seite, weil er gleichzeitig aktive Reserve, Momentum und den nächsten Freischaltpfad über Training, Ernährung und Gewohnheiten hinweg zeigt.',
      'This layer makes your app feel coached without paying for AI: daily control, weekly consistency, recovery friction, and behavioural follow-through in one place.':
          'Diese Ebene gibt deiner App das Gefühl von Coaching, ohne für AI zu zahlen: tägliche Kontrolle, wöchentliche Konsistenz, Regenerations-Reibung und Verhaltens-Follow-through an einem Ort.',
      'This screen turns raw health-store samples into recovery context, hidden load, and trend structure instead of isolated numbers.':
          'Dieser Bildschirm verwandelt rohe Health-Store-Samples in Erholungskontext, versteckte Last und Trendstruktur statt isolierter Zahlen.',
      'Ticket board': 'Ticket-Board',
      'Time': 'Zeit',
      'Timeline': 'Zeitleiste',
      'Today': 'Heute',
      'Today\\\'s operating habits': 'Heutige Betriebsgewohnheiten',
      'Toggles client-side and server-side fallback resilience mechanisms.':
          'Schaltet clientseitige und serverseitige Fallback-Resilienzmechanismen um.',
      'Tracked meet lanes': 'Erfasste Wettkampfbahnen',
      'Training rhythm': 'Trainingsrhythmus',
      'Translace myofibril': 'Translation der Myofibrillen',
      'Trust Arbitration': 'Vertrauens-Arbitrierung',
      'Turn replay into defaults, not just hindsight.':
          'Mach aus dem Replay Voreinstellungen, nicht nur Rückblick.',
      'Turn thin evidence into a safe operating mode, not confused hesitation.':
          'Mach aus dünner Evidenz einen sicheren Betriebsmodus, kein verwirrtes Zögern.',
      'UNUSED FEATURES (PRUNING OPPORTUNITIES)':
          'UNGENUTZTE FUNKTIONEN (KÜRZUNGSPOTENZIAL)',
      'UPGRADOVAT': 'UPGRADEN',
      'Unfollow': 'Nicht mehr folgen',
      'Use this as a runway, not a second brain. The goal is to reduce friction before the race, not create more browsing.':
          'Nutze das als Startbahn, nicht als zweites Gehirn. Ziel ist weniger Reibung vor dem Wettkampf, nicht mehr Herumklicken.',
      'VAGUS RESET COMPLETED': 'VAGUS-RESET ABGESCHLOSSEN',
      'VDOT RACE PREDICTOR & ENVIRONMENTAL SHIFT':
          'VDOT-RENNPROGNOSE & UMWELTKORREKTUR',
      'VE SLOTU': 'IM SLOT',
      'VEGF-A SIGNALIZACE:': 'VEGF-A-SIGNALISIERUNG:',
      'VENTILACE O2 (VO2 EKIV.)': 'O2-VENTILATION (VO2-ÄQUIV.)',
      'VIZUALIZACE ANATOMIE': 'ANATOMIE-VISUALISIERUNG',
      'VO2 Max & Aerobic Threshold': 'VO2 Max & aerobe Schwelle',
      'VSTOUPIT DO CYBER-RPG NEXUS': 'CYBER-RPG-NEXUS BETRETEN',
      'VSTOUPIT DO KRUHU': 'IN DEN WURFRING TRETEN',
      'VSTOUPIT DO RAYDU': 'DEM RAYD BEITRETEN',
      'OTEVŘÍT SQUAD ROSTER': 'SQUAD-ROSTER ÖFFNEN',
      'SPUSTIT ŠTAFETU': 'STAFFEL STARTEN',
      'SPUSTIT VÍCEBOJ': 'MEHRKAMPF STARTEN',
      'CO-OP CECHOVNÍ RAIDs & SOUBOJE': 'KOOP-GILDEN-RAIDS & KÄMPFE',
      'AKTIVNÍ VÍKENDOVÝ BOSS': 'AKTIVER WOCHENEND-BOSS',
      'ÚTOČIT (1 km = 10 dmg)': 'ANGREIFEN (1 km = 10 dmg)',
      'PŘÍSPĚVKY CECHU': 'GILDENBEITRÄGE',
      'CECHOVNÍ VÁLKA (LIVE)': 'GILDENKRIEG (LIVE)',
      'Aktivní': 'Aktiv',
      'Neaktivní': 'Inaktiv',
      'Skóre': 'Punktzahl',
      'Kapitán': 'Kapitän',
      'Vyzyvatel': 'Herausforderer',
      'Pacemaker': 'Schrittmacher',
      'Ultra Runner': 'Ultraläufer',
      'Sprinter': 'Sprinter',
      'TÝMOVÝ SQUAD ROSTER': 'TEAM-SQUAD-ROSTER',
      'PRÁVĚ BĚŽÍ': 'LÄUFT GERADE',
      'Naposledy aktivní': 'Zuletzt aktiv',
      'Super poježdění, počasí vyšlo perfektně!':
          'Tolle Fahrt, das Wetter war perfekt!',
      'Zítra dlouhý běh, kdo se přidá?': 'Morgen langer Lauf, wer ist dabei?',
      'Super running! 👍': 'Super Lauf! 👍',
      'DAILY': 'TÄGLICH',
      'WEEKLY': 'WÖCHENTLICH',
      'Daily {completed}/{total}': 'Täglich {completed}/{total}',
      'Weekly {completed}/{total}': 'Wöchentlich {completed}/{total}',
      '{count} to claim': '{count} abholbereit',
      'Reset in {h}h {m}m': 'Zurücksetzen in {h}h {m}m',
      'Reset in {days} days': 'Zurücksetzen in {days} Tagen',
      'Hold race-ready body': 'Halte den Körper wettkampfbereit',
      'Keep the fans moving': 'Halte die Fans in Bewegung',
      'Complete the weekly block': 'Schließe den wöchentlichen Block ab',
      'Take first podium': 'Hole das erste Podium',
      'Secure podiums': 'Sichere dir Podiumsplätze',
      'Reach prestige checkpoint': 'Erreiche den Prestige-Kontrollpunkt',
      'CAREER HONORS': 'KARRIERE-EHREN',
      'LEGENDARY': 'LEGENDÄR',
      'EPIC': 'EPISCH',
      'RARE': 'SELTEN',
      'COMMON': 'GEWÖHNLICH',
      'RACING': 'RENNEN',
      'MILESTONES': 'MEILENSTEINE',
      'PROGRESS': 'FORTSCHRITT',
      'Unlocked: {date}': 'Freigeschaltet: {date}',
      'NOT YET UNLOCKED': 'NOCH NICHT FREIGESCHALTET',
      'SEASON': 'SAISON',
      'COMMUNITY': 'COMMUNITY',
      'COMPLETED': 'ABGESCHLOSSEN',
      'VYMAZAT': 'LÖSCHEN',
      'Ventilace 110 L/min': 'Ventilation 110 L/min',
      'Version': 'Version',
      'View details': 'Details anzeigen',
      'Voda (ml):': 'Wasser (ml):',
      'Vyberte konverzaci...': 'Wähle eine Unterhaltung...',
      'WEEKLY BIOMETRICAL AURA CREATOR (WRAPPED)':
          'WÖCHENTLICHER BIOMETRISCHER AURA-CREATOR (WRAPPED)',
      'WEEKLY GUILD RAID BOSS ARENA': 'WÖCHENTLICHE GILDEN-RAIDBOSS-ARENA',
      'WELCOME BACK': 'WILLKOMMEN ZURÜCK',
      'WOLFFOVA REMODELACE:': 'WOLFF-REMODELLIERUNG:',
      'WORLD RECORD': 'WELTREKORD',
      'Waiting for live HTTP requests to populate latency metrics...':
          'Warte auf Live-HTTP-Anfragen, um die Latenzmetriken zu füllen...',
      'Wake Anchor & Circadian Stability':
          'Aufwach-Anker & zirkadiane Stabilität',
      'Wake Anchor Time': 'Anker-Aufwachzeit',
      'Wake first': 'Zuerst aufwachen',
      'Watch': 'Beobachten',
      'Watchlist carry': 'Watchlist-Übertrag',
      'Weekly Autopilot': 'Wöchentlicher Autopilot',
      'Weekly OS': 'Wochen-OS',
      'Welcome back,': 'Willkommen zurück,',
      'Welcome to RUNCYRA': 'Willkommen bei RUNCYRA',
      'What happens next': 'Was als Nächstes passiert',
      'Whole recipe': 'Ganzes Rezept',
      'Why the center says this': 'Warum das Center das sagt',
      'Why this profile matters': 'Warum dieses Profil wichtig ist',
      'Widget Studio': 'Widget-Studio',
      'YOUR PROFILE': 'DEIN PROFIL',
      'You can compete in other events too, but your focus event gives +20% XP and faster stat growth.':
          'Du kannst auch in anderen Disziplinen antreten, aber deine Fokus-Disziplin bringt +20% XP und schnelleres Attributwachstum.',
      'Your adaptive dashboard': 'Dein adaptives Dashboard',
      'Your biology finally has a command layer.':
          'Deine Biologie hat endlich eine Steuerungsebene.',
      'Your name will appear in race broadcasts, leaderboards, and sponsor deals.':
          'Dein Name erscheint in Rennübertragungen, Bestenlisten und Sponsorenverträgen.',
      'ZAPNOUT': 'EINSCHALTEN',
      'ZASTAVIT RESET TRENINK': 'STOPP RESET TRAINING',
      'Zen Coach': 'Zen-Coach',
      'Zkusit znovu': 'Erneut versuchen',
      'Zone': 'Zone',
      'days': 'Tage',
      'mOsm / kg H2O': 'mOsm / kg H2O',
      'mTORC1 FOSFORYLACE:': 'mTORC1-PHOSPHORYLIERUNG:',
      'min/km': 'min/km',
      'ml / kg / min': 'ml / kg / min',
      'mmol/L (Sarkoplazma)': 'mmol/L (Sarkoplasma)',
      'rDNA BIOGENEZE:': 'rDNA-BIOGENESE:',
      'ΔP = -3.5 mmHg': 'ΔP = -3.5 mmHg',
      '👹 LACTIC OVERLORD (LVL 3)': '👹 LAKTAT-OBERHERR (LVL 3)',
      '🧬 BIOMECHANIKA': '🧬 BIOMECHANIK',
      'Build your\nnutrition system': 'Bau dir dein\nErnährungssystem',
      'The Wake Anchor acts as a circadian rhythm stabilizer. By setting a fixed wake-up anchor, you align your body\'s biological clock, which stabilizes melatonin release, makes sleep onset easier, and increases sleep efficiency.':
          'Der Wake Anchor stabilisiert den zirkadianen Rhythmus. Eine feste Aufstehzeit richtet deine innere Uhr aus, stabilisiert die Melatoninausschüttung, erleichtert das Einschlafen und erhöht die Schlafeffizienz.',
      'You have the right to:\n\n• Access your personal data\n• Correct inaccurate data\n• Delete your account and data\n• Export your data in a portable format\n• Opt out of certain data collection\n\nTo exercise these rights, please contact us through the app.':
          'Du hast das Recht:\n\n• Auf deine personenbezogenen Daten zuzugreifen\n• Unrichtige Daten zu berichtigen\n• Dein Konto und deine Daten zu löschen\n• Deine Daten in einem portablen Format zu exportieren\n• Bestimmter Datenerhebung zu widersprechen\n\nWende dich zur Ausübung dieser Rechte über die App an uns.',
      'Explore the architecture and dependencies of Runcyra\'s 112+ modules.':
          'Erkunde Architektur und Abhängigkeiten der über 112 Module von Runcyra.',
      'The game becomes stickier when today\'s season objectives are explicit instead of hidden inside scattered numbers.':
          'Das Spiel bindet stärker, wenn die heutigen Saisonziele klar sichtbar sind statt in verstreuten Zahlen zu stecken.',
      'Your data is stored securely using industry-standard encryption. We use AWS Serverless as our backend service provider, which maintains appropriate security certifications and protocols.\n\nYou can export or delete your data at any time through the app settings.':
          'Deine Daten werden sicher und mit branchenüblicher Verschlüsselung gespeichert. Als Backend-Anbieter nutzen wir AWS Serverless, das über entsprechende Sicherheitszertifizierungen und -verfahren verfügt.\n\nDu kannst deine Daten jederzeit in den App-Einstellungen exportieren oder löschen.',
      'Here\'s what happened': 'Das ist passiert',
      'This section hit a snag.\nTry again in a moment.':
          'Dieser Abschnitt hat gehakt.\nVersuch es gleich noch einmal.',
      'LET\'S GO': 'LOS GEHT\'S',
      'To use certain features of the App, you may need to create an account. You are responsible for:\n\n• Maintaining the confidentiality of your login credentials\n• All activities that occur under your account\n• Notifying us immediately of any unauthorized use\n\nWe reserve the right to suspend or terminate accounts that violate these terms.':
          'Für bestimmte Funktionen der App musst du eventuell ein Konto anlegen. Du bist verantwortlich für:\n\n• Die Vertraulichkeit deiner Zugangsdaten\n• Alle Aktivitäten unter deinem Konto\n• Die sofortige Meldung unbefugter Nutzung\n\nWir behalten uns vor, Konten zu sperren oder zu kündigen, die gegen diese Bedingungen verstoßen.',
      'Open the lab and health vault so recovery decisions can lean on longer-horizon biological context, not only today\'s live device signals.':
          'Öffne Labor und Gesundheitstresor, damit sich Regenerationsentscheidungen auf längerfristigen biologischen Kontext stützen und nicht nur auf die heutigen Live-Signale der Geräte.',
      'Today\'s operating habits': 'Heutige Arbeitsgewohnheiten',
      'Save today\'s check-in': 'Heutigen Check-in speichern',
      'We collect information you provide directly to us, such as:\n\n• Account information (name, email, profile picture)\n• Training data (activities, routes, heart rate, pace, elevation)\n• Equipment information (shoes, bikes)\n• Personal records and achievements\n\nWe also collect data from connected services like Strava, including your activities and performance metrics.':
          'Wir erheben Daten, die du uns direkt gibst, zum Beispiel:\n\n• Kontodaten (Name, E-Mail, Profilbild)\n• Trainingsdaten (Aktivitäten, Routen, Herzfrequenz, Pace, Höhenmeter)\n• Ausrüstungsdaten (Schuhe, Räder)\n• Persönliche Bestleistungen und Erfolge\n\nAußerdem erheben wir Daten aus verbundenen Diensten wie Strava, einschließlich deiner Aktivitäten und Leistungswerte.',
      'Simulate Tomorrow\'s Workout': 'Morgiges Training simulieren',
      'We use the information we collect to:\n\n• Provide, maintain, and improve our services\n• Track your training progress and performance\n• Calculate training zones, streaks, and achievements\n• Sync data with connected third-party services\n• Send you notifications about your training\n• Ensure data accuracy and security':
          'Wir verwenden die erhobenen Daten, um:\n\n• Unsere Dienste bereitzustellen, zu betreiben und zu verbessern\n• Deinen Trainingsfortschritt und deine Leistung zu verfolgen\n• Trainingszonen, Serien und Erfolge zu berechnen\n• Daten mit verbundenen Drittdiensten zu synchronisieren\n• Dir Benachrichtigungen zum Training zu senden\n• Datengenauigkeit und Sicherheit zu gewährleisten',
      'The App provides fitness tracking and analytics tools. While we strive to ensure data accuracy, we cannot guarantee the precision of all measurements (heart rate, pace, distance, elevation, etc.). Use the data as a reference tool, not as medical or professional advice.\n\nConsult with qualified professionals for training programs, health assessments, or any medical concerns.':
          'Die App bietet Werkzeuge zum Fitness-Tracking und zur Analyse. Wir bemühen uns um genaue Daten, können die Präzision aller Messungen (Herzfrequenz, Pace, Distanz, Höhenmeter usw.) aber nicht garantieren. Nutze die Daten als Orientierung, nicht als medizinischen oder fachlichen Rat.\n\nWende dich bei Trainingsplänen, Gesundheitsuntersuchungen oder gesundheitlichen Beschwerden an qualifizierte Fachleute.',
      'You agree to use the App only for lawful purposes and in accordance with these Terms. You shall not:\n\n• Use the App in any way that violates applicable laws\n• Attempt to gain unauthorized access to any systems\n• Interfere with or disrupt the App or servers\n• Transmit any harmful code or malicious content\n• Impersonate any person or entity':
          'Du verpflichtest dich, die App nur für rechtmäßige Zwecke und im Einklang mit diesen Bedingungen zu nutzen. Du darfst nicht:\n\n• Die App auf eine Weise nutzen, die geltendes Recht verletzt\n• Unbefugten Zugriff auf Systeme versuchen\n• Die App oder Server stören oder beeinträchtigen\n• Schädlichen Code oder bösartige Inhalte übertragen\n• Dich als eine andere Person oder Stelle ausgeben',
      'Apply & Replan': 'Übernehmen & neu planen',
      'COACH ENGINE': 'COACH-ENGINE',
      'CONFIDENCE: 94%': 'KONFIDENZ: 94 %',
      'Calculate': 'Berechnen',
      'Coaching Profile & Context': 'Coaching-Profil & Kontext',
      'Coaching Profile updated & synced. Plan is recalculating!':
          'Coaching-Profil aktualisiert und synchronisiert. Der Plan wird neu berechnet!',
      'Edit Pace Zones': 'Pace-Zonen bearbeiten',
      'FINISHED': 'ABGESCHLOSSEN',
      'FRESHNESS: LIVE': 'FRISCHE: LIVE',
      'Launch Module Now': 'Modul jetzt starten',
      'Loading live secondary cues...':
          'Sekundäre Live-Signale werden geladen...',
      'Max (slower)': 'Max (langsamer)',
      'Min (faster)': 'Min (schneller)',
      'No matching actions or screens found.':
          'Keine passenden Aktionen oder Screens gefunden.',
      'No matching modules found.': 'Keine passenden Module gefunden.',
      'No modules found matching filters.':
          'Keine Module passen zu den Filtern.',
      'Open achievements': 'Erfolge öffnen',
      'Open athletics board': 'Leichtathletik-Board öffnen',
      'Open career': 'Karriere öffnen',
      'Open custom food': 'Eigenes Lebensmittel öffnen',
      'Open event hub': 'Event-Hub öffnen',
      'Open game challenges': 'Spiel-Challenges öffnen',
      'Open game stats': 'Spielstatistiken öffnen',
      'Open live record': 'Live-Aufzeichnung öffnen',
      'Open manual session': 'Manuelle Einheit öffnen',
      'Open meet lobby': 'Meeting-Lobby öffnen',
      'Open meet radar': 'Meet Radar öffnen',
      'Open physio rehab': 'Physio-Reha öffnen',
      'Open plan export': 'Plan-Export öffnen',
      'Open post-session story': 'Story nach der Einheit öffnen',
      'Open race companion': 'Race Companion öffnen',
      'Open recipe builder': 'Rezept-Builder öffnen',
      'Open rhythm runner': 'Rhythm Runner öffnen',
      'Open social feed': 'Social Feed öffnen',
      'Open sponsor': 'Sponsor öffnen',
      'Open streak meaning': 'Bedeutung der Serie öffnen',
      'Open talent tree': 'Talentbaum öffnen',
      'Open training calendar': 'Trainingskalender öffnen',
      'Open training plan': 'Trainingsplan öffnen',
      'Open wellness detail': 'Wellness-Detail öffnen',
      'Pinned screen to top': 'Screen oben angeheftet',
      'Recent activity data is loading...':
          'Aktuelle Aktivitätsdaten werden geladen...',
      'Scientific Labs': 'Wissenschaftliche Labore',
      'Search modules...': 'Module durchsuchen...',
      'Diagnostics': 'Diagnostik',
      'Neuro & Cog': 'Neuro & Kognition',
      'Biometrics': 'Biometrie',
      'Physics & Gear': 'Physik & Ausrüstung',
      'Error loading athlete': 'Fehler beim Laden des Athleten',
      'Search...': 'Suchen...',
      'System Health & Diagnostics': 'Systemzustand & Diagnose',
      'Training zones': 'Trainingszonen',
      'Unpinned screen': 'Screen gelöst',
      'Visual Sitemap Explorer': 'Visueller Sitemap-Explorer',
      // Interpolated templates: trWith / trPlural placeholders, not
      // Dart interpolation — see TranslatableString.trWith.
      '+{amount} XP earned from a rewarded ad':
          '+{amount} XP aus einer belohnten Anzeige',
      'Add to {meal}': 'Hinzufügen zu: {meal}',
      'Add {discipline} Record': '{discipline}-Rekord hinzufügen',
      'Are you sure you want to retire "{item}"?':
          'Willst du „{item}“ wirklich ausmustern?',
      'Athlete watchlist quick action failed: {error}':
          'Schnellaktion für die Athleten-Watchlist fehlgeschlagen: {error}',
      'Cloud keys: {keys}': 'Cloud-Schlüssel: {keys}',
      'Cloud updated: {date}': 'Cloud aktualisiert: {date}',
      'Coach command failed: {error}': 'Coach-Befehl fehlgeschlagen: {error}',
      'Combo: x{count}': 'Combo: x{count}',
      'Contains {discipline}': 'Enthält {discipline}',
      'Creator export failed: {error}':
          'Creator-Export fehlgeschlagen: {error}',
      'Current: {kcal} kcal': 'Aktuell: {kcal} kcal',
      'Current: {phase}': 'Aktuell: {phase}',
      'Decision for {date}. The coach is combining training data with your readiness check-in.':
          'Entscheidung für {date}. Der Coach kombiniert Trainingsdaten mit deinem Readiness-Check-in.',
      'Delete "{performance}" from {discipline}?':
          '„{performance}“ aus {discipline} löschen?',
      'Diagnostics error: {error}': 'Diagnosefehler: {error}',
      'Edit {discipline} Record': 'Rekord bearbeiten: {discipline}',
      'Edit {food}': '{food} bearbeiten',
      'Error getting location: {error}':
          'Fehler beim Ermitteln des Standorts: {error}',
      'Error loading data: {error}': 'Fehler beim Laden der Daten: {error}',
      'Event hub quick action failed: {error}':
          'Schnellaktion im Event-Hub fehlgeschlagen: {error}',
      'Fantasy quick action failed: {error}':
          'Fantasy-Schnellaktion fehlgeschlagen: {error}',
      'First watch bonus unlocked: +{amount} XP. That was the premium day-1 reward.':
          'Bonus für das erste Ansehen freigeschaltet: +{amount} XP. Das war die Premium-Belohnung für Tag 1.',
      'From Level {from} to Level {to}': 'Von Level {from} auf Level {to}',
      'GPS Art: {mode}': 'GPS-Kunst: {mode}',
      'Goal: {target}g': 'Ziel: {target}g',
      'Google sign-in failed: {error}':
          'Google-Anmeldung fehlgeschlagen: {error}',
      'Hydration quick add failed: {error}':
          'Schnelles Hinzufügen der Hydration fehlgeschlagen: {error}',
      'Import failed: {error}': 'Import fehlgeschlagen: {error}',
      'Imported {n} activity|Imported {n} activities|Imported {n} activities':
          '{n} Aktivität importiert|{n} Aktivitäten importiert|{n} Aktivitäten importiert',
      'LIVE REMINDER: {meet}': 'LIVE-ERINNERUNG: {meet}',
      'Last successful sync: {date}':
          'Letzte erfolgreiche Synchronisierung: {date}',
      'Last sync attempt: {time}': 'Letzter Sync-Versuch: {time}',
      'Last sync error: {error}':
          'Fehler bei der letzten Synchronisierung: {error}',
      'Level {level} • {rank}': 'Level {level} • {rank}',
      'Loading {stadium}': '{stadium} wird geladen',
      'Logged {amount} ml hydration into Today.':
          '{amount} ml Hydration in Heute eingetragen.',
      'Low {low}%  •  Moderate {moderate}%  •  High {high}%':
          'Niedrig {low}%  •  Mittel {moderate}%  •  Hoch {high}%',
      'Member since {date}': 'Mitglied seit {date}',
      'Mission forge failed: {error}':
          'Mission schmieden fehlgeschlagen: {error}',
      'Most neglected right now: {discipline}.':
          'Momentan am meisten vernachlässigt: {discipline}.',
      'New {imported} • Replaced {replaced} • Upgraded {upgraded} • Removed {removed}':
          'Neu {imported} • Ersetzt {replaced} • Aktualisiert {upgraded} • Entfernt {removed}',
      'Nutrients per {amount}{unit}': 'Nährstoffe pro {amount}{unit}',
      'Open conquest map • {reset}': 'Eroberungskarte öffnen • {reset}',
      'Place #{place} • {event}': 'Platz #{place} • {event}',
      'Quick add as {category} even if the exact database item is missing.':
          'Schnell als {category} hinzufügen, auch wenn der genaue Datenbankeintrag fehlt.',
      'Reset in {time}': 'Reset in {time}',
      'Scanned item looks like {scanned}, but you are in {category}.':
          'Der gescannte Artikel sieht nach {scanned} aus, aber du bist in {category}.',
      'Selected reward slot {slot}': 'Ausgewählter Belohnungs-Slot {slot}',
      'Show only matches for: {discipline}':
          'Nur Wettkämpfe anzeigen für: {discipline}',
      'Started {time}': 'Gestartet {time}',
      'Starts today at {time} in {venue}': 'Beginnt heute um {time} in {venue}',
      'Story export failed: {error}': 'Story-Export fehlgeschlagen: {error}',
      'Success: {definition}': 'Erfolg: {definition}',
      'Supplement quick action failed: {error}':
          'Schnellaktion für das Supplement fehlgeschlagen: {error}',
      'Sync done: {imported} new, {replaced} replaced, {upgraded} upgraded, {skipped} skipped, {duplicates} duplicates removed.':
          'Synchronisierung fertig: {imported} neu, {replaced} ersetzt, {upgraded} aktualisiert, {skipped} übersprungen, {duplicates} Duplikate entfernt.',
      'Sync failed: {error}': 'Synchronisierung fehlgeschlagen: {error}',
      'TOP RESULTS: {discipline}': 'TOP-ERGEBNISSE: {discipline}',
      'This barcode is not in the nutrition database yet. You can still use it as a scanned {category} and log it immediately.':
          'Dieser Barcode ist noch nicht in der Nährwertdatenbank. Du kannst ihn trotzdem als gescannten Eintrag vom Typ {category} verwenden und sofort eintragen.',
      'This estimate watches the activities you already have and every new one you add, but it currently needs steady running sessions with distance and time to calculate a reliable VO2max trend. Filtered activities in view: {count}.':
          'Diese Schätzung berücksichtigt deine vorhandenen Aktivitäten und jede neue, die du hinzufügst, benötigt aber gleichmäßige Laufeinheiten mit Distanz und Zeit, um einen verlässlichen VO2max-Trend zu berechnen. Gefilterte Aktivitäten in der Ansicht: {count}.',
      'Trap: {trap}': 'Falle: {trap}',
      'Travel days before race: {days}': 'Reisetage vor dem Wettkampf: {days}',
      'You already earned {xp} XP today by supporting the game.':
          'Du hast heute durch deine Unterstützung des Spiels bereits {xp} XP verdient.',
      'Zone {zone}: {description}': 'Zone {zone}: {description}',
      '{amount} ml remaining to target': 'Noch {amount} ml bis zum Ziel',
      '{athlete} already has enough live proof to turn progress into social output.':
          '{athlete} hat bereits genug Live-Nachweise, um Fortschritt in Social-Content zu verwandeln.',
      '{athlete} is one of the live names shaping the {discipline} story right now. This is exactly the kind of athletics signal worth tracking and sharing.':
          '{athlete} ist einer der aktuellen Namen, die gerade die Geschichte von {discipline} prägen. Genau solche Leichtathletik-Signale lohnt es sich zu verfolgen und zu teilen.',
      '{athlete} owns the current spotlight lead with {mark} from {venue}. Reopening this board should feel like checking a live athletics cover, not a static table.':
          '{athlete} führt derzeit mit {mark} ({venue}). Diese Übersicht soll sich wie ein lebendiges Leichtathletik-Cover anfühlen, nicht wie eine statische Tabelle.',
      '{body}\\n\\nThis zone is available in safe mode while the advanced 3D world is being stabilized.':
          '{body}\\n\\nDiese Zone ist im sicheren Modus verfügbar, während die erweiterte 3D-Welt stabilisiert wird.',
      '{claimed}/{total} claimed': '{claimed}/{total} eingelöst',
      '{count} today': '{count} heute',
      '{distance} km total': '{distance} km gesamt',
      '{name} Performance Lab': '{name} – Leistungslabor',
      '{n} active zone|{n} active zones|{n} active zones':
          '{n} aktive Zone|{n} aktive Zonen|{n} aktive Zonen',
      '{n} creator-ready surface|{n} creator-ready surfaces|{n} creator-ready surfaces':
          '{n} Creator-fertiges Format|{n} Creator-fertige Formate|{n} Creator-fertige Formate',
      '{n} day|{n} days|{n} days': '{n} Tag|{n} Tage|{n} Tage',
      '{n} discipline scheduled|{n} disciplines scheduled|{n} disciplines scheduled':
          '{n} Disziplin geplant|{n} Disziplinen geplant|{n} Disziplinen geplant',
      '{n} idea|{n} ideas|{n} ideas': '{n} Idee|{n} Ideen|{n} Ideen',
      '{n} more capability is mapped in this domain.|{n} more capabilities are mapped in this domain.|{n} more capabilities are mapped in this domain.':
          'In diesem Bereich ist noch {n} weitere Fähigkeit zugeordnet.|In diesem Bereich sind noch {n} weitere Fähigkeiten zugeordnet.|In diesem Bereich sind noch {n} weitere Fähigkeiten zugeordnet.',
      '{n} pick|{n} picks|{n} picks': '{n} Tipp|{n} Tipps|{n} Tipps',
      '{n} roadmap capability|{n} roadmap capabilities|{n} roadmap capabilities':
          '{n} Roadmap-Funktion|{n} Roadmap-Funktionen|{n} Roadmap-Funktionen',
      '{n} saved story|{n} saved stories|{n} saved stories':
          '{n} gespeicherter Artikel|{n} gespeicherte Artikel|{n} gespeicherte Artikel',
      '{n} session|{n} sessions|{n} sessions':
          '{n} Einheit|{n} Einheiten|{n} Einheiten',
      '{n} tracked athlete|{n} tracked athletes|{n} tracked athletes':
          '{n} verfolgter Athlet|{n} verfolgte Athleten|{n} verfolgte Athleten',
      '{percent}% of calorie goal': '{percent} % des Kalorienziels',
      '{performance} • Prestige {prestige} • Fans {fans}':
          '{performance} • Prestige {prestige} • Fans {fans}',
      '{progress}/{target} progress': '{progress}/{target} Fortschritt',
      '{rival} sits {gap} with OVR {ovr} and {xp} XP. Close the gap by converting training sessions into race-ready output.':
          '{rival} liegt {gap} mit OVR {ovr} und {xp} XP. Schließe die Lücke, indem du Trainingseinheiten in wettkampfreife Leistung umwandelst.',
      '{title} • {current}/{target} • {participants} athletes':
          '{title} • {current}/{target} • {participants} Athleten',
      '{unlocked} / {total} badges unlocked':
          '{unlocked} / {total} Abzeichen freigeschaltet',
      '{unlocked} / {total} unlocked': '{unlocked} / {total} freigeschaltet',
      '{venue} • {surface} • travel {days} d':
          '{venue} • {surface} • Anreise {days} d',
      '{zone} held {percentage}% of the session.':
          '{zone} machte {percentage}% der Einheit aus.',
      '+{coins} coins/week · {bonus}% XP':
          '+{coins} Münzen/Woche · {bonus}% XP',
      '+{percent}% stres': '+{percent}% Stress',
      '3D HOLOSCAN x{scale}': '3D-HOLOSCAN x{scale}',
      'A deeper read of your last {n} day.|A deeper read of your last {n} days.|A deeper read of your last {n} days.':
          'Ein tieferer Blick auf deinen letzten {n} Tag.|Ein tieferer Blick auf deine letzten {n} Tage.|Ein tieferer Blick auf deine letzten {n} Tage.',
      'Active clients: {count}': 'Aktive Kunden: {count}',
      'Add your own context for {day}.{month}.{year} so score changes make more sense later.':
          'Füge deinen eigenen Kontext für den {day}.{month}.{year} hinzu, damit Score-Änderungen später mehr Sinn ergeben.',
      'BPM SPEED: x{multiplier}': 'BPM-TEMPO: x{multiplier}',
      'COLLECTION {name}': 'KOLLEKTION {name}',
      'Calibrating... {percent}%': 'Kalibriere... {percent}%',
      'Cyberspace Binaural Rhythm - {genre}':
          'Cyberspace-Binauralrhythmus - {genre}',
      'DELTA WAVES: {amp} %': 'DELTA-WELLEN: {amp} %',
      'DNA Metylace (Me): {value}%': 'DNA-Methylierung (Me): {value}%',
      'EXPORTUJI BIOMETRICKOU AURU: {percent}%':
          'EXPORTIERE BIOMETRISCHE AURA: {percent}%',
      'Exchange {leg} / {total}': 'Wechsel {leg} / {total}',
      'FIDELITY INDEX: {value}%': 'FIDELITY-INDEX: {value}%',
      'GPS Route Attached: {distance} km, +{elevation} m elevation gain!':
          'GPS-Route angehängt: {distance} km, +{elevation} m Höhengewinn!',
      'Hlasitost TTS asistenta: {volume}%':
          'Lautstärke des TTS-Assistenten: {volume}%',
      'INDEX: {value}': 'INDEX: {value}',
      'Latest {latest} • best window {window}':
          'Zuletzt {latest} • bester Bereich {window}',
      'Load: {load}': 'Belastung: {load}',
      'MATCHED @ {bpm} BPM': 'ANGEPASST @ {bpm} BPM',
      'MENTAL STAMINA: {percent}%': 'MENTALE AUSDAUER: {percent}%',
      'Monthly value: {amount}': 'Monatlicher Wert: {amount}',
      'Moving time: {duration}': 'Bewegungszeit: {duration}',
      'Next: {meet}': 'Nächster: {meet}',
      'OSMOLALITA: {value} mOsm/kg': 'OSMOLALITÄT: {value} mOsm/kg',
      'Official timing cross-validation verified place {place} at exactly {time} seconds.':
          'Die offizielle Zeitmessung bestätigte Platz {place} bei exakt {time} Sekunden.',
      'Planned TSS: {tss}': 'Geplanter TSS: {tss}',
      'RENDERING OVERLAY: {percent}%': 'OVERLAY WIRD GERENDERT: {percent}%',
      'Receptor: {percent} %': 'Rezeptor: {percent} %',
      'Rychlost RNA-Pol II: {speed}x': 'RNA-Pol-II-Geschwindigkeit: {speed}x',
      'Season {season} · Week {week}': 'Saison {season} · Woche {week}',
      'Season {season} · Week {week}/{total}':
          'Saison {season} · Woche {week}/{total}',
      'Sektor padne za: {n} sekundu!|Sektor padne za: {n} sekundy!|Sektor padne za: {n} sekund!':
          'Sektor fällt in: {n} Sekunde!|Sektor fällt in: {n} Sekunden!|Sektor fällt in: {n} Sekunden!',
      'Still missing: {signals}': 'Fehlt noch: {signals}',
      'TARGET PACE: {pace} min/km': 'ZIELTEMPO: {pace} min/km',
      'TOTAL: {hours} HRS': 'GESAMT: {hours} STD',
      'Target count: {count}': 'Zielanzahl: {count}',
      'Tomorrow: CTL {ctl} · ATL {atl} · TSB {tsb}{acwr}':
          'Morgen: CTL {ctl} · ATL {atl} · TSB {tsb}{acwr}',
      'Transkripce {gene}: {rate} tx/sec':
          'Transkription {gene}: {rate} tx/sec',
      'UV index: {value}': 'UV-Index: {value}',
      'VIRAL MOMENT: {reason}': 'VIRALER MOMENT: {reason}',
      'Vliv frakce: {faction}': 'Fraktionseinfluss: {faction}',
      'Vulnerability: {risk}%': 'Verletzlichkeit: {risk}%',
      'You are aligned as a {type} athlete today. Training stability is your core asset.':
          'Du bist heute als {type}-Athlet ausgerichtet. Trainingsstabilität ist dein wichtigstes Kapital.',
      '{angle}° pitch': '{angle}° Neigung',
      '{base} base • {weighted} weighted':
          '{base} Basis • {weighted} gewichtet',
      '{base}/100 base -> {weighted}/100 weighted':
          '{base}/100 Basis -> {weighted}/100 gewichtet',
      '{challenge} claimed! +{xp} XP  +{coins}🪙':
          '{challenge} eingelöst! +{xp} XP  +{coins}🪙',
      '{count} active clients · {focus}': 'Aktive Klienten: {count} · {focus}',
      '{count} clients · {revenue}/mo': 'Kunden: {count} · {revenue}/Mon.',
      '{count} samples • last seen {lastSeen}':
          'Stichproben: {count} • zuletzt {lastSeen}',
      '{driver} • {uplift}/100 expected uplift':
          '{driver} • {uplift}/100 erwarteter Zuwachs',
      '{gain}/100 expected gain • {status}':
          '{gain}/100 erwarteter Zugewinn • {status}',
      '{level} priority': 'Priorität {level}',
      '{minutes} min • {kcal} kcal • {protein} g protein':
          '{minutes} min • {kcal} kcal • {protein} g Protein',
      '{ms} ms airborne': '{ms} ms in der Luft',
      '{n} export|{n} exports|{n} exports':
          '{n} Export|{n} Exporte|{n} Exporte',
      '{n} min|{n} mins|{n} mins': '{n} Min.|{n} Min.|{n} Min.',
      '{n} recent session is currently feeding this academy state.|{n} recent sessions are currently feeding this academy state.|{n} recent sessions are currently feeding this academy state.':
          '{n} aktuelle Einheit fließt derzeit in diesen Akademie-Status ein.|{n} aktuelle Einheiten fließen derzeit in diesen Akademie-Status ein.|{n} aktuelle Einheiten fließen derzeit in diesen Akademie-Status ein.',
      '{n} sekunda lag|{n} sekundy lag|{n} sekund lag':
          '{n} Sekunde Verzögerung|{n} Sekunden Verzögerung|{n} Sekunden Verzögerung',
      '{percent}% confidence': '{percent}% Konfidenz',
      '{percent}% stabilita': '{percent}% Stabilität',
      '{percent}% to goal': '{percent}% zum Ziel',
      '{phase} (Day {day})': '{phase} (Tag {day})',
      '{progress} • {count} athletes joined':
          '{progress} • {count} Athleten dabei',
      '{ranks} · {slots} ve slotech': '{ranks} · {slots} in Slots',
      '{score}/100 momentum': '{score}/100 Momentum',
      '{state} recovery state': 'Regenerationsstatus: {state}',
      '{summary} Focus lane: {focus}.': '{summary} Fokusbereich: {focus}.',
      '{tier} tier · Based on your best personal record ({distance}m in {time})':
          'Stufe {tier} · basiert auf deinem besten persönlichen Rekord ({distance} m in {time})',
      '{type} energy in {event} with readiness {readiness}/100 and {fans} fans watching the climb.':
          '{type}-Energie in {event} mit Bereitschaft {readiness}/100 und {fans} Fans, die den Aufstieg verfolgen.',
      '{unlocked} OF {total} UNLOCKED': '{unlocked} VON {total} FREIGESCHALTET',
      '{value}% RIZIKO': '{value}% RISIKO',
      '{value}% efektivita': '{value}% Effizienz',
      '{wins} wins · #{rank} national': '{wins} Siege · #{rank} national',
      'Level {from} to level {to}': 'Von Level {from} auf Level {to}',
      '{body}\n\nThis zone is available in safe mode while the advanced 3D world is being stabilized.':
          '{body}\n\nDieser Bereich ist im abgesicherten Modus verfügbar, solange die erweiterte 3D-Welt stabilisiert wird.',
      '{completed} / {total} MEETS DONE':
          '{completed} / {total} WETTKÄMPFE ERLEDIGT',
      'Lane {lane}': 'Bahn {lane}',
      'Prestige {prestige}': 'Prestige {prestige}',
      '{points} pts': '{points} Pkt.',
      '{score}/100 load health': '{score}/100 Belastungszustand',
      'Gap: {gap}': 'Lücke: {gap}',
      'Server Time: {time}': 'Serverzeit: {time}',
      '{date} • {slot} • {sport}': '{date} • {slot} • {sport}',
      'Test complete! Score: {score}': 'Test abgeschlossen! Punktzahl: {score}',
      'Week {week}': 'Woche {week}',
      'Clients: {count}': 'Kunden: {count}',
      '{source} • {count} biomarkers': '{source} • {count} Biomarker',
      '{count} IN BUFFER': '{count} IM PUFFER',
      '{n} Kudos|{n} Kudos|{n} Kudos': '{n} Kudos|{n} Kudos|{n} Kudos',
      'Log the signal for {date} so the coach can decide how aggressive today should be.':
          'Trag das Signal für {date} ein, damit der Coach entscheiden kann, wie fordernd der heutige Tag werden soll.',
      '{count} quality runs contributed to this estimate in {range}. The model now leans on your best recent valid efforts, so rebuilding fitness after a break should look more like a controlled rise instead of being flattened by easy days.':
          'Zu dieser Schätzung haben {count} hochwertige Läufe beigetragen ({range}). Das Modell stützt sich jetzt auf deine besten jüngsten gültigen Leistungen, sodass der Formaufbau nach einer Pause eher wie ein kontrollierter Anstieg aussieht, statt von lockeren Tagen gedrückt zu werden.',
      'Why now: {reason}': 'Warum jetzt: {reason}',
      'Week {week} · {round} · {event}': 'Woche {week} · {round} · {event}',
      'Load: {load}%': 'Last: {load}%',
      'EXPERT TIP: {tip}': 'EXPERTENTIPP: {tip}',
      '{count} clients · {retention}': 'Kunden: {count} · {retention}',
      'Verdict updated to {verdict}.': 'Urteil aktualisiert auf {verdict}.',
      'Time: {time}': 'Zeit: {time}',
      '{n} Comment|{n} Comments|{n} Comments':
          '{n} Kommentar|{n} Kommentare|{n} Kommentare',
      '+{xp} XP (Nutrition & Resilience)': '+{xp} XP (Ernährung & Resilienz)',
      'Export failed: {error}': 'Export fehlgeschlagen: {error}',
      'Edit {discipline} Power': 'Leistung bearbeiten: {discipline}',
      'Athlete card export failed: {error}':
          'Export der Athletenkarte fehlgeschlagen: {error}',
      '{name} Upgraded': 'Verbessert: {name}',
      'COACH — {phase}': 'COACH — {phase}',
      'PRO TIP: {tip}': 'PROFI-TIPP: {tip}',
      '{score}/100 conversion health': '{score}/100 Conversion-Gesundheit',
      'Error saving configuration: {error}':
          'Fehler beim Speichern der Konfiguration: {error}',
      'Time Saved: -{seconds}s': 'Zeitersparnis: -{seconds}s',
      '{phase} phase • {date}': 'Phase {phase} • {date}',
      'Readiness: {title}': 'Bereitschaft: {title}',
      'Now Level {level}': 'Jetzt Level {level}',
      '{delta} fans': '{delta} Fans',
      'Recommended: {type}': 'Empfohlen: {type}',
      'Predominant in: {duration}': 'Vorherrschend bei: {duration}',
      'Monthly price: {price}': 'Monatspreis: {price}',
      'Exchange {number}': 'Wechsel {number}',
      '{n} ad left today.|{n} ads left today.|{n} ads left today.':
          'Heute noch {n} Anzeige übrig.|Heute noch {n} Anzeigen übrig.|Heute noch {n} Anzeigen übrig.',
      'Wind {wind}': 'Wind {wind}',
      'Week {week} / 20': 'Woche {week} / 20',
      'Energy: {energy}%': 'Energie: {energy}%',
      '{n} call|{n} calls|{n} calls': '{n} Aufruf|{n} Aufrufe|{n} Aufrufe',
      'State: {state}': 'Status: {state}',
      'Lvl {level}': 'Lvl {level}',
      '{n} pt|{n} pts|{n} pts': '{n} Pkt.|{n} Pkt.|{n} Pkt.',
      '{seconds}s ACTIVE': '{seconds}s AKTIV',
      'Remaining today: {n} ad. First reward = 50 XP, then 10 XP for the next five.|Remaining today: {n} ads. First reward = 50 XP, then 10 XP for the next five.|Remaining today: {n} ads. First reward = 50 XP, then 10 XP for the next five.':
          'Heute verbleibend: {n} Anzeige. Erste Belohnung = 50 XP, danach 10 XP für die nächsten fünf.|Heute verbleibend: {n} Anzeigen. Erste Belohnung = 50 XP, danach 10 XP für die nächsten fünf.|Heute verbleibend: {n} Anzeigen. Erste Belohnung = 50 XP, danach 10 XP für die nächsten fünf.',
      '{value} Ratio': 'Verhältnis {value}',
      'Unlocked {date}': 'Freigeschaltet {date}',
      'National Rank: #{rank}': 'Nationaler Rang: #{rank}',
      'Next unlock: {title}': 'Nächste Freischaltung: {title}',
      'Conversion score: {score}': 'Conversion-Score: {score}',
      'Deep Link ID: {id}': 'Deep-Link-ID: {id}',
      'TACTICAL BATTLEFIELD MAP: {district}':
          'TAKTISCHE SCHLACHTFELDKARTE: {district}',
      'Prestige {value}': 'Prestige {value}',
      '{event} · Week {week}': '{event} · Woche {week}',
      'SEASON {season}': 'SAISON {season}',
      '{n} tracked|{n} tracked|{n} tracked':
          '{n} beobachtet|{n} beobachtet|{n} beobachtet',
      '{window} · {count} participants': '{window} · {count} Teilnehmer',
      'Flow {level}/4': 'Stärke {level}/4',
      'Failed to set degradation simulation: {error}':
          'Festlegen der Degradationssimulation fehlgeschlagen: {error}',
      'RANK: #{rank}': 'RANG: #{rank}',
      '{n} module|{n} modules|{n} modules': '{n} Modul|{n} Module|{n} Module',
      'Bonus: {bonus}': 'Bonus: {bonus}',
      'START SEASON {season}': 'SAISON {season} STARTEN',
      'Use "{query}"': '"{query}" verwenden',
      'Target: {value}': 'Ziel: {value}',
      'Cycle log updated: {symptom}': 'Zyklusprotokoll aktualisiert: {symptom}',
      'REPLAY RESULT: {code}': 'REPLAY-ERGEBNIS: {code}',
      'Wind: {value} m/s': 'Wind: {value} m/s',
      'Day card export failed: {error}':
          'Export der Tageskarte fehlgeschlagen: {error}',
      'Last auto-replan trigger: {time}':
          'Letzte Auto-Neuplanung ausgelöst: {time}',
      'SEASON {season} CALENDAR': 'KALENDER SAISON {season}',
      'Injury: {status} — performance penalty applies':
          'Verletzung: {status} — Leistungsabzug wird angewendet',
      '{sensor} · connected {time}': '{sensor} · verbunden {time}',
      'Participants: {count}': 'Teilnehmer: {count}',
      'Replay failed: {error}': 'Erneutes Senden fehlgeschlagen: {error}',
      'fresh venue': 'frischer Austragungsort',
      'latest mark': 'neueste Leistung',
      'hot country': 'gefragtes Land',
      'dominant region': 'Hauptregion',
      'top source': 'Top-Quelle',
      'This is the freshest winning mark in the current filtered world.':
          'Dies ist die neueste Siegleistung in der aktuell gefilterten Welt.',
      'Fresh venue signal from {venue} keeps this list feeling alive instead of static.':
          'Frische Signale vom Austragungsort {venue} lassen diese Liste lebendig statt statisch wirken.',
      'Live Today': 'Heute live',
      'Tomorrow': 'Morgen',
      'Completed': 'Beendet',
      'T-{days} days': 'In {days} Tagen',
      'Send meet alerts': 'Wettkampf-Benachrichtigungen senden',
      'Notify 1 hour before first discipline starts.':
          '1 Stunde vor Beginn der ersten Disziplin benachrichtigen.',
      'Removed meet from event hub': 'Wettkampf aus dem Event-Hub entfernt',
      'Added meet to event hub': 'Wettkampf zum Event-Hub hinzugefügt',
      'Removed from athlete watchlist':
          'Aus Athleten-Beobachtungsliste entfernt',
      'Added to athlete watchlist':
          'Zur Athleten-Beobachtungsliste hinzugefügt',
      'Reminder alert set for this meet':
          'Erinnerungs-Alarm für diesen Wettkampf eingestellt',
      'Removed reminder alert for this meet':
          'Erinnerungs-Alarm für diesen Wettkampf entfernt',
      'Lesson mastered': 'Lektion gemeistert',
      'Mark mastered': 'Als gemeistert markieren',
      'Mastered': 'Gemeistert',
      'Drill now': 'Jetzt üben',
      'Mastery check': 'Meisterschaftstest',
      'Focus {event}': 'Fokus: {event}',
      '{completed}/{total} mastered': '{completed}/{total} gemeistert',
      'Journey markers': 'Saison-Meilensteine',
      'Season checkpoints in view': 'Saison-Checkpoints im Blick',
      'Story mode': 'Story-Modus',
      'Progress reads like one arc':
          'Fortschritt liest sich wie ein Handlungsbogen',
      '{n} marker|{n} markers|{n} markers':
          '{n} Markierung|{n} Markierungen|{n} Markierungen',
      'Primary': 'Hauptmetrik',
      'Secondary': 'Sekundärmetrik',
      'Countdown': 'Countdown',
      'Race pressure window': 'Wettkampf-Zeitfenster',
      'Mental cue': 'Mentaler Impuls',
      'Keep the execution simple': 'Halte die Ausführung einfach',
      'Conditions': 'Bedingungen',
      'Pacing': 'Wettkampftempo',
      'Surface system signals': 'Systemsignale der Oberflächen',
      'This is what makes the layer better than normal widgets: it is built around decision priority, not around mirroring app chrome.':
          'Das unterscheidet diese Ebene von normalen Widgets: Sie orientiert sich an Entscheidungsprioritäten, nicht an App-Chrome-Kopien.',
      'Native surface export': 'Nativer Oberflächen-Export',
      'This layer turns surface presets into widget-ready payloads for iOS storage, so the system is prepared for native widgets and watch surfaces instead of stopping at mock previews.':
          'Diese Schicht transformiert Voreinstellungen in einsatzbereite Payloads für den iOS-Speicher, bereit für native Widgets und Watch-Zifferblätter.',
      'Waiting for first export': 'Warten auf ersten Export',
      'App Group ready': 'App-Gruppe bereit',
      'Local defaults fallback': 'Lokaler Speicher-Fallback',
      'Export the current surface logic to native storage and make the widget layer operationally ready.':
          'Exportiert Oberflächenlogik in den nativen Speicher und macht das Widget betriebsbereit.',
      'Storage': 'Speicher',
      'Exported': 'Exportiert',
      '{exported}/{total} surfaces': '{exported}/{total} Oberflächen',
      'Last sync': 'Letzte Synchronisation',
      'Not exported yet': 'Noch nicht exportiert',
      'Native Live Activity on Lockscreen (iOS Lockscreen)':
          'Native Live-Aktivität auf dem Sperrbildschirm (iOS Lockscreen)',
      'Lockscreen Live Activity simulator. Choose a template, configure parameters, and sync it with your system via the export payload bridge.':
          'Sperrbildschirm-Simulator für Live-Aktivitäten. Wählen Sie eine Vorlage, passen Sie Parameter an und synchronisieren Sie über die Bridge.',
      'Jet Lag window': 'Jet-Lag-Fenster',
      'Surface presets': 'Oberflächen-Vorlagen',
      'Each preset is a previewable surface logic, not just a style tile. The value is in what signal gets promoted onto limited space.':
          'Jede Vorlage ist vorschaufähige Logik, nicht nur eine Designkachel. Der Wert liegt im richtigen Signal auf engstem Raum.',
      'Creator mode exports': 'Creator-Modus-Exporte',
      'This is now a real creator workflow: render-ready athlete cards with direct share/export actions for IG and TikTok-native surfaces.':
          'Echter Creator-Workflow: renderfertige Athletenkarten mit direktem Export für Instagram und TikTok.',
      'Headline': 'Überschrift',
      'Preparing export...': 'Export wird vorbereitet...',
      'Share creator surface': 'Creator-Karte teilen',
      'Instagram Story': 'Instagram-Story',
      'HALO BLUR (GLOW)': 'HALO-UNSCHÄRFE (GLOW)',
      'GLASS OPACITY': 'GLAS-TRANSPARENZ',
      'METRIC FONT SIZE': 'SCHRIFTGRÖSSE DER METRIK',
      'THEME ACCENT COLOR': 'THEMENFARBE',
      'Preset name': 'Vorlagenname',
      'Surface type': 'Oberflächentyp',
      'Secondary label': 'Sekundäre Beschriftung',
      'Priority label': 'Prioritäts-Label',
      'Native payload exported for {count} surfaces.':
          'Native Payload für {count} Oberflächen exportiert.',
      'Native payload export completed.':
          'Nativer Payload-Export abgeschlossen.',
      'Tomorrow protection': 'Schutz für morgen',
      'Open nutrition': 'Ernährung öffnen',
      'Open recovery': 'Regeneration öffnen',
      'Running Calculator & Zones': 'Laufrechner & Zonen',
      'Determine your VDOT index from a reference run and get instant training zones and estimated race times. The calculator automatically adjusts (slows) paces depending on heat and altitude.':
          'Ermitteln Sie Ihren VDOT-Index aus einem Referenzlauf und erhalten Sie sofortige Trainingszonen und geschätzte Rennzeiten. Der Rechner passt die Tempi automatisch an Hitze und Höhe an.',
      'PACE ADJUSTMENT SHIFT': 'TEMPO-KORREKTURVERSCHIEBUNG',
      'OPTIMAL CLIMATE': 'OPTIMALES KLIMA',
      'CAUSED SLOWDOWN: +{pct}%': 'VERLANGSAMUNG: +{pct}%',
      '5K BENCHMARK TIME': '5-KM-REFERENZZEIT',
      'Revert to my actual effort':
          'Auf meine tatsächliche Leistung zurücksetzen',
      'AMBIENT AIR TEMPERATURE (°C)': 'UMGEBUNGSTEMPERATUR (°C)',
      'TRAINING ALTITUDE (M)': 'TRAININGSHÖHE (M)',
      'YOUR DANIELS VDOT INDEX': 'DEIN DANIELS-VDOT-INDEX',
      'High correlation with VO2 Max': 'Hohe Korrelation mit VO2max',
      'TRAINING PACES & PACE ZONES': 'TRAININGSRHYTHMEN & TEMPOZONEN',
      'RACE TIME PREDICTIONS': 'RENNZEITPROGNOSEN',
      'WEATHER & CLIMATE RECOMMENDATION': 'WETTER- & KLIMAEMPFEHLUNG',
      'RACE TACTICS & GHOST RUNNER': 'RENNTAKTIK & GHOST RUNNER',
      'PACING STRATEGY': 'TEMPOSTRATEGIE',
      'TACTICS & FUELING PLAN': 'TAKTIK & ERNÄHRUNGSPLAN',
      'KM SPLITS BREAKDOWN': 'KILOMETER-TEMPOAUFSCHLÜSSELUNG',
      'START GHOST RUNNER': 'GHOST RUNNER STARTEN',
      'Close tactics': 'Taktik schließen',
      'TARGET TIME': 'ZIELZEIT',
      'POWER (EST)': 'LEISTUNG (GESCHÄTZT)',
      'AUTONOMOUS AI TRAINING ASSISTANT': 'AUTONOMER KI-TRAININGSASSISTENT',
      'OPTIMAL STRAIN': 'OPTIMALE BELASTUNG',
      'ACTIVE RECOVERY': 'AKTIVE ERHOLUNG',
      'REDUCED STRAIN': 'REDUZIERTE BELASTUNG',
      'INPUT METABOLIC SIGNALS': 'METABOLISCHE EINGANGSSIGNALE',
      'Muscle / Physical Strain (Garmin HRV)':
          'Muskuläre / Physische Belastung (Garmin HRV)',
      'Subjective Mental Strain (Stress)':
          'Subjektive mentale Belastung (Stress)',
      'CNS Cognitive Fatigue (Stroop Test)':
          'Kognitive ZNS-Ermüdung (Stroop-Test)',
      'APPROVE & ADAPT PLAN': 'PLAN GENEHMIGEN & ANPASSEN',
      'AI Autopilot successfully adapted the weekly plan. Strain Budget set to {budget}.':
          '🤖 KI-Autopilot hat den Wochenplan erfolgreich angepasst. Belastungsbudget auf {budget} gesetzt.',
      'NEXT-DAY READINESS (PREDICTOR)': 'BEREITSCHAFT FÜR MORGEN (PROGNOSE)',
      'Ready for load': 'Bereit für Belastung',
      'Slightly fatigued': 'Leicht ermüdet',
      'Caution needed': 'Vorsicht geboten',
      'Rest required': 'Ruhe erforderlich',
      'Show calculation factors ({count})':
          'Berechnungsfaktoren anzeigen ({count})',
      'LOAD RATIO (ACWR)': 'BELASTUNGSVERHÄLTNIS (ACWR)',
      'NOT ENOUGH DATA YET': 'NOCH NICHT GENUG DATEN',
      'MICROCYCLE STORY': 'MIKROZYKLUS-GESCHICHTE',
      'WEEKLY AI REPORT': 'WÖCHENTLICHER KI-BERICHT',
      'MONTHLY SUMMARY': 'MONATLICHE ZUSAMMENFASSUNG',
      'START CHAT WITH AI COACH': 'CHAT MIT KI-COACH STARTEN',
      'Not enough data yet': 'Noch nicht genug Daten',
      'Under-training': 'Untertraining',
      'Optimal Sweet Spot': 'Optimaler Sweet Spot',
      'High Injury Risk': 'Hohes Verletzungsrisiko',
      'Over-training Danger Zone': 'Übertrainings-Gefahrenzone',
      'Easy Recovery': 'Leichte Regeneration',
      'Tempo Session': 'Tempo-Einheit',
      'Extreme Threshold': 'Extremer Schwellenbereich',
      'Active days': 'Aktive Tage',
      'Nutrition days': 'Ernährungstage',
      'Longest streak': 'Längste Serie',
      'Refresh streaks': 'Serien aktualisieren',
      'Select activities': 'Aktivitäten auswählen',
      'Import {n} activities': '{n} Aktivitäten importieren',
      'Voice Input': 'Spracheingabe',
      'Processing...': 'Wird verarbeitet...',
      'New chat': 'Neuer Chat',
      'Ask your AI Coach': 'Frag deinen KI-Coach',
      'Ask anything about training zones, VO2max, nutrition, or recovery debt.':
          'Frage alles zu Trainingszonen, VO2max, Ernährung oder Erholungsdefizit.',
      'Write a message...': 'Nachricht schreiben...',
      'Total Distance': 'Gesamtdistanz',
      'Sessions': 'Einheiten',
      'Record live activity': 'Live-Aktivität aufzeichnen',
      'Track GPS, distance, pace or speed directly from your phone.':
          'GPS, Distanz, Tempo oder Geschwindigkeit direkt vom Smartphone erfassen.',
      'Add manually': 'Manuell hinzufügen',
      'Log a completed workout with custom values.':
          'Erfassen Sie ein absolviertes Workout mit benutzerdefinierten Werten.',
      'Import file': 'Datei importieren',
      'Bring in GPX, FIT or TCX activity files.':
          'Aktivitätsdateien im GPX-, FIT- oder TCX-Format importieren.',
      'See what the latest session means before you stack the next load.':
          'Verstehe die letzte Einheit, bevor die nächste Belastung folgt.',
      'Open streaks': 'Serien öffnen',
      'Check whether discipline, protein or recovery is the live repeatable edge.':
          'Prüfe, ob Disziplin, Protein oder Erholung dein wiederholbarer Vorteil ist.',
      'Track live': 'Live tracken',
      'Add session': 'Einheit hinzufügen',
      'Strava connected': 'Strava verbunden',
      'Connect flow ready': 'Verbindung bereit',
      'Weekly guardrails': 'Wöchentliche Leitplanken',
      'Latest readout': 'Neueste Auswertung',
      'Meaningful loop': 'Bedeutungsvoller Loop',
      'Athletic reports': 'Athletikberichte',
      'Hide Map': 'Karte ausblenden',
      'Show Map': 'Karte anzeigen',
      'Share performance card': 'Leistungskarte teilen',
      'Open overlay studio': 'Overlay-Studio öffnen',
      'Sharing...': 'Wird geteilt...',
      'Generate a clean shareable story card from this activity in seconds.':
          'Erstelle in Sekundenschnelle eine saubere, teilbare Story-Karte aus dieser Aktivität.',
      'Ideal for a PB run, race result, long run, or clean comeback post.':
          'Ideal für eine Bestzeit, ein Rennergebnis, einen langen Lauf oder einen Comeback-Post.',
      'None': 'Keine',
      'Saving...': 'Wird gespeichert...',
      'Selected': 'Ausgewählt',
      'Runs': 'Läufe',
      'ATHLETE WEALTH & STORE': 'ATHLETEN-TRESOR & STORE',
      'Refresh balance': 'Guthaben aktualisieren',
      'Purchase complete! 💎': 'Kauf abgeschlossen! 💎',
      'You successfully purchased {title} (+{gems} 💎 and +{bonusCredits} EC). Your account has been updated.':
          'Du hast erfolgreich {title} (+{gems} 💎 und +{bonusCredits} EC) gekauft. Dein Konto wurde aktualisiert.',
      'Purchase was cancelled or failed.':
          'Der Kauf wurde abgebrochen oder ist fehlgeschlagen.',
      'Reward credited: +{gems} 💎 and +{credits} EC!':
          'Belohnung gutgeschrieben: +{gems} 💎 und +{credits} EC!',
      'Failed to load video. Please try again later.':
          'Video konnte nicht geladen werden. Bitte versuche es später erneut.',
      'Not enough gems! You need at least {gems} 💎.':
          'Nicht genug Diamanten! Du benötigst mindestens {gems} 💎.',
      'Exchanged {gems} 💎 for {credits} EC!':
          '{gems} 💎 gegen {credits} EC eingetauscht!',
      'Starter Pack already claimed.':
          'Starter-Paket wurde bereits beansprucht.',
      'Starter Pack activated! ⚡️': 'Starter-Paket aktiviert! ⚡️',
      'You received 150 💎, 35,000 EC, and 1x Streak Shield. Your streak is safe!':
          'Du hast 150 💎, 35.000 EC und 1x Streak-Schild erhalten. Deine Serie ist sicher!',
      'Starter Pack purchase was cancelled.':
          'Kauf des Starter-Pakets wurde abgebrochen.',
      'Not enough gems! You need {cost} 💎 for a Streak Shield.':
          'Nicht genug Diamanten! Du benötigst {cost} 💎 für ein Streak-Schild.',
      'Streak Shield purchased! You have {count}x 🛡️':
          'Streak-Schild gekauft! Du besitzt {count}x 🛡️',
      'GREAT': 'SUPER',
      'ELITE VIP ACTIVE': 'ELITE VIP AKTIV',
      'VIP MEMBERSHIP ACTIVE': 'VIP-MITGLIEDSCHAFT AKTIV',
      'STANDARD ACCOUNT': 'STANDARDKONTO',
      'ELITE VIP 👑': 'ELITE VIP 👑',
      'OLYMPIC PRO': 'OLYMPIC PRO',
      'FREE ATHLETE': 'FREE ATHLET',
      '25% Boutique Discount & VIP Status': '25% Boutique-Rabatt & VIP-Status',
      '15% Boutique Discount & 3D Races': '15% Boutique-Rabatt & 3D-Rennen',
      'Unlock premium boutique discounts and 3D races':
          'Schalte Premium-Boutique-Rabatte und 3D-Rennen frei',
      'Monthly sponsor dividend: +50,000 EC / +500 💎':
          'Monatliche Sponsorendividende: +50.000 EC / +500 💎',
      'Weekly sponsor dividend: +25,000 EC / +50 💎':
          'Wöchentliche Sponsorendividende: +25.000 EC / +50 💎',
      'Upgrade to Runcyra PRO or ELITE and get regular gems and coins.':
          'Upgrade auf Runcyra PRO oder ELITE und erhalte regelmäßig Diamanten und Münzen.',
      'GET VIP MEMBERSHIP': 'VIP-MITGLIEDSCHAFT HOLEN',
      'ENERGY CREDITS': 'ENERGY CREDITS',
      'DIAMOND GEMS': 'DIAMANT-GEMS',
      'Daily Free Reward': 'Tägliche Gratis-Belohnung',
      'Watch a video and get +5 💎 and +2,500 EC ({count} left today)':
          'Video ansehen und +5 💎 und +2.500 EC erhalten (heute noch {count} übrig)',
      'WATCH': 'ANSEHEN',
      'EXHAUSTED': 'AUFGEBRAUCHT',
      'Olympic Starter Pack activated ✓ (Thank you for your support!)':
          'Olympia-Starter-Paket aktiviert ✓ (Danke für deine Unterstützung!)',
      'LIMITED OFFER': 'LIMITIERTES ANGEBOT',
      '-80% DISCOUNT': '-80% RABATT',
      'Olympic Starter Pack ⚡️': 'Olympia-Starter-Paket ⚡️',
      'Exclusive bundle for a rocket start and streak protection.':
          'Exklusives Paket für einen Raketenstart und Serien-Schutz.',
      'Diamonds': 'Diamanten',
      'Energy EC': 'Energie EC',
      'Streak Shield': 'Streak-Schild',
      'Originally {price}': 'Ursprünglich {price}',
      'GET FOR {price}': 'FÜR {price} HOLEN',
      'STREAK SHIELD 🛡️': 'SERIEN-SCHILD (STREAK SHIELD) 🛡️',
      'Running streak protection': 'Schutz deiner Laufserie',
      '{count}x IN STOCK': '{count}x AUF LAGER',
      'Missed a day due to illness or fatigue? The shield activates automatically and your streak stays intact.':
          'Einen Tag wegen Krankheit oder Müdigkeit verpasst? Das Schild aktiviert sich automatisch und deine Serie bleibt erhalten.',
      'Price: ': 'Preis: ',
      'BUY FOR {gems} 💎': 'FÜR {gems} 💎 KAUFEN',
      'DIAMOND GEM VAULT 💎': 'DIAMANTEN-TRESOR: PAKETE 💎',
      'Official in-app purchases for immediate gear and recovery upgrades.':
          'Offizielle In-App-Käufe für sofortige Ausrüstungs- und Erholungs-Upgrades.',
      'Pouch of Diamonds': 'Beutel voller Diamanten',
      'Sack of Diamonds': 'Sack voller Diamanten',
      'Chest of Diamonds': 'Truhe voller Diamanten',
      'Olympic Safe': 'Olympia-Tresor',
      'MOST POPULAR': 'AM BELIEBTESTEN',
      'BEST VALUE': 'BESTES ANGEBOT',
      'VIP MAX': 'VIP MAX',
      '+{gems} 💎  |  +{credits} EC bonus':
          '+{gems} 💎  |  +{credits} EC Bonus',
      'EXCHANGE: GEMS TO ENERGY': 'WECHSELSTUBE: DIAMANTEN ZU ENERGIE',
      'Exchange 10 💎 for 15,000 EC': '10 💎 gegen 15.000 EC tauschen',
      'Instant conversion with no fees': 'Sofortige gebührenfreie Umwandlung',
      'EXCHANGE': 'TAUSCHEN',
      'ARSENAL': 'ARSENAL',
      'Equipped gear': 'Ausgerüstete Ausrüstung',
      'Missing {coins} for bundle {name}':
          'Für das Set {name} fehlen dir {coins}',
      'Purchased and equipped: {item}': 'Gekauft und ausgerüstet: {item}',
      'Daily deal — {discount}% off.': 'Tagesangebot — {discount} % Rabatt.',
      'Item will be equipped immediately after purchase.':
          'Gegenstand wird nach dem Kauf sofort ausgerüstet.',
      'Balance after purchase': 'Guthaben nach dem Kauf',
      'Bundle {name}': 'Set {name}',
      'Collection activates and adds its set bonus.':
          'Das Set wird aktiviert und schaltet seinen Bonus frei.',
      'OWNED': 'IM BESITZ',
      'PRESTIGE {prestige}': 'PRESTIGE {prestige}',
      'SPONSORED': 'GESPONSERT',
      'UNLOCK IN PRO': 'IN PRO FREISCHALTEN',
      'UNLOCK IN PLUS': 'IN PLUS FREISCHALTEN',
      'Data not available.': 'Daten sind nicht verfügbar.',
      'Send support email to {email}': 'Support-E-Mail an {email} senden',
      'Fan': 'Fan',
      'Live Beacon is unavailable in offline mode.':
          'Live Beacon ist im Offline-Modus nicht verfügbar.',
      'Track my live workout ({athlete}) on RunCyra Live Beacon: {url}':
          'Verfolge mein Live-Training ({athlete}) auf RunCyra Live Beacon: {url}',
      'Server connection is offline. Stay disciplined and focus on safe completion of your planned session once connected again.':
          'Serververbindung ist offline. Bleib diszipliniert und beende deine geplante Einheit sicher, sobald du wieder verbunden bist.',
      'Give me a tough challenge!': 'Gib mir eine harte Herausforderung!',
      'How do I push through fatigue?': 'Wie überwinde ich Müdigkeit?',
      'Why run block starts?': 'Warum Blockstarts trainieren?',
      'Server connection is offline. Take a deep breath, prioritize recovery, and check your connection before asking again.':
          'Serververbindung ist offline. Atme tief durch, priorisiere die Erholung und prüfe deine Verbindung vor dem nächsten Versuch.',
      'How should I breathe today?': 'Wie sollte ich heute atmen?',
      'How to calm my mind before a race?':
          'Wie beruhige ich meinen Kopf vor dem Rennen?',
      'What to do for calf tightness?': 'Was tun bei Wadenverhärtung?',
      'Offline right now, but keep showing up! Check your connection and try sending your message again soon.':
          'Gerade offline, aber bleib dran! Prüfe deine Verbindung und sende die Nachricht bald erneut.',
      'I need encouragement!': 'Ich brauche Motivation!',
      'How to celebrate today\'s workout?':
          'Wie feiere ich das heutige Training?',
      'Hydration recommendations': 'Empfehlungen zur Flüssigkeitszufuhr',
      'Sorry, the server is currently unavailable. Please check your internet connection and try sending your question again.':
          'Entschuldigung, der Server ist derzeit nicht erreichbar. Bitte prüfe deine Internetverbindung und sende deine Frage erneut.',
      'What is my ACWR ratio?': 'Wie hoch ist mein ACWR-Wert?',
      'Explain Zone 2 training': 'Erkläre Zone-2-Training',
      'Offline Mode (On-device)': 'Offline-Modus (Auf dem Gerät)',
      'Online Mode (Cloud Sync)': 'Online-Modus (Cloud-Synchronisierung)',
      'The app works 100% offline. Disciplines, local biometrics, and workouts are saved directly on your device.':
          'Die App funktioniert zu 100 % offline. Alle Disziplinen, lokale Biometrie und Trainings werden direkt auf deinem Gerät gespeichert.',
      'The app syncs your workouts and backups with cloud services.':
          'Die App synchronisiert deine Trainingsdaten und Backups mit Cloud-Diensten.',
      'Anti-Cheat: Unrealistic maximum running speed ({speed} km/h). Workout was rejected.':
          'Anti-Cheat: Unrealistische maximale Laufgeschwindigkeit ({speed} km/h) erkannt. Einheit abgelehnt.',
      'Anti-Cheat: Average speed ({speed} km/h) exceeds human biological limits for continuous running.':
          'Anti-Cheat: Durchschnittsgeschwindigkeit ({speed} km/h) überschreitet menschliche Grenzen für kontinuierliches Laufen.',
      'Anti-Cheat: Mismatch detected between high pace ({speed} km/h) and low heart rate ({hr} bpm). Possible assisted movement.':
          'Anti-Cheat: Missverhältnis zwischen hohem Tempo ({speed} km/h) und niedriger Herzfrequenz ({hr} bpm) erkannt. Verdacht auf motorisierte Unterstützung.',
      'Offline mode: Workout was signed locally and queued for sync.':
          'Offline-Modus: Training wurde lokal signiert und für die Synchronisierung eingereiht.',
      'Workout verified by anti-cheat and saved.':
          'Training durch Anti-Cheat überprüft und gespeichert.',
      'AWS ingestion server is temporarily unavailable. Workout was saved safely locally.':
          'Der AWS-Ingestion-Server ist vorübergehend nicht erreichbar. Das Training wurde sicher lokal gespeichert.',
      'Invalid response format from server':
          'Ungültiges Antwortformat vom Server',
      'Could not retrieve a response.':
          'Antwort konnte nicht abgerufen werden.',
      'Running Training & Zone 2 (Offline Cache)':
          'Lauftraining & Zone 2 (Offline-Cache)',
      'What are my weak spots?': 'Was sind meine Schwachstellen?',
      'Signed in with Google. Data restored from cloud.':
          'Mit Google angemeldet. Daten aus der Cloud wiederhergestellt.',
      'Google account connected successfully.':
          'Google-Konto erfolgreich verbunden.',
      'Signed in with Apple. Data restored from cloud.':
          'Mit Apple angemeldet. Daten aus der Cloud wiederhergestellt.',
      'Apple account connected successfully.':
          'Apple-Konto erfolgreich verbunden.',
      'Apple sign-in failed: {error}':
          'Apple-Anmeldung fehlgeschlagen: {error}',
      'Sign out of account?': 'Vom Konto abmelden?',
      'Your data remains safely stored in the cloud and on your device. Cloud sync will pause until you sign in again.':
          'Deine Daten bleiben sicher in der Cloud und auf deinem Gerät gespeichert. Die Synchronisierung pausiert bis zur nächsten Anmeldung.',
      'You have been signed out.': 'Du wurdest erfolgreich abgemeldet.',
      'Cloud sync completed successfully.':
          'Cloud-Synchronisierung erfolgreich abgeschlossen.',
      'Backup skipped: {reason}': 'Backup übersprungen: {reason}',
      'no changes': 'keine Änderungen',
      'Restore data from cloud?': 'Daten aus der Cloud wiederherstellen?',
      'Downloads your saved workouts, personal records, and settings from cloud backup.':
          'Lädt deine gespeicherten Trainings, Bestzeiten und Einstellungen aus dem Cloud-Backup.',
      'Download and restore data': 'Daten laden und wiederherstellen',
      'Data successfully restored from cloud.':
          'Daten erfolgreich aus der Cloud wiederhergestellt.',
      'Backup restore failed: {error}':
          'Wiederherstellung fehlgeschlagen: {error}',
      'Backup restore failed.': 'Wiederherstellung fehlgeschlagen.',
      'Cloud backup found, local data is up to date.':
          'Cloud-Backup gefunden, lokale Daten sind aktuell.',
      'No cloud backup found.': 'Kein Cloud-Backup gefunden.',
      'Permanently delete account?': 'Konto dauerhaft löschen?',
      'This action is irreversible under Apple Guideline 5.1.1 and GDPR. All cloud data, workouts, personal records, and local storage will be permanently deleted.':
          'Diese Aktion ist gemäß Apple-Richtlinie 5.1.1 und DSGVO endgültig. Alle Cloud-Daten, Trainings, Rekorde und der lokale Speicher werden dauerhaft gelöscht.',
      'DELETE PERMANENTLY': 'DAUERHAFT LÖSCHEN',
      'Failed to delete cloud data. Local data was preserved — check your connection and try again.':
          'Cloud-Daten konnten nicht gelöscht werden. Lokale Daten blieben erhalten — prüfe deine Verbindung und versuche es erneut.',
      'Your account and all associated data were permanently deleted.':
          'Dein Konto und alle zugehörigen Daten wurden dauerhaft gelöscht.',
      'Account deletion error: {error}':
          'Fehler beim Löschen des Kontos: {error}',
      'Not available': 'Nicht verfügbar',
      'Cloud backup diagnostics': 'Cloud-Backup-Diagnose',
      'Local storage': 'Lokaler Speicher',
      'Loading...': 'Wird geladen...',
      '{keys} keys ({total} entries)': '{keys} Schlüssel ({total} Einträge)',
      'Last cloud backup': 'Letztes Cloud-Backup',
      'Verifying...': 'Wird geprüft...',
      'Not signed in': 'Nicht angemeldet',
      'Backup not found': 'Backup nicht gefunden',
      'Last data restore': 'Letzte Wiederherstellung',
      'Pending outgoing changes': 'Ausstehende Änderungen',
      'Changes pending': 'Änderungen ausstehend',
      'Up to date': 'Aktuell',
      'Last sync error': 'Letzter Synchronisierungsfehler',
      'No errors': 'Keine',
      'PROFILE & CLOUD ACCOUNT': 'PROFIL & CLOUD-KONTO',
      'Workout data, personal records, and biometrics are encrypted in the cloud.':
          'Trainingsdaten, Bestzeiten und Biometrie sind verschlüsselt in der Cloud gespeichert.',
      'Google account': 'Google-Konto',
      'Backup error': 'Backup-Fehler',
      'Sync pending': 'Sync ausstehend',
      'Backup active': 'Backup aktiv',
      'Sync now': 'Jetzt synchronisieren',
      'Upload latest workouts to cloud':
          'Neueste Trainings in die Cloud hochladen',
      'Restore from backup': 'Aus Backup wiederherstellen',
      'Download workouts and PRs from cloud':
          'Trainings und Bestzeiten aus der Cloud laden',
      'Cloud backup details': 'Cloud-Backup-Details',
      'View': 'Anzeigen',
      'Delete account and personal data':
          'Konto & personenbezogene Daten löschen',
      'Irreversible deletion of account and all data under Apple & GDPR rules':
          'Endgültige Löschung von Konto und allen Daten gemäß Apple & DSGVO',
      'CLOUD BACKUP & SYNC': 'CLOUD-BACKUP & SYNC',
      'Sign in for automatic encrypted backup of workouts, biometrics, and cross-device sync.':
          'Melde dich für automatische verschlüsselte Backups von Trainings, Biometrie und Geräte-Sync an.',
      'Back up your athlete profile': 'Sichere dein Athletenprofil',
      'Sign in with Google or Apple to keep your training data, personal records, and biomechanics safe.':
          'Melde dich mit Google oder Apple an, um Trainingsdaten, Bestzeiten und Biomechanik sicher aufzubewahren.',
      'By signing in, you agree to ': 'Mit der Anmeldung akzeptierst du ',
      'Continue with Apple': 'Mit Apple fortfahren',
      'Continue with Google': 'Mit Google fortfahren',
      'Full effort': 'Voller Einsatz',
      'Maintenance': 'Erhaltung',
      'Today\'s load & intensity': 'Heutige Belastung & Intensität',
      'Today\'s target workout distance': 'Heutige Zieldistanz des Trainings',
      'Could not complete Strava connection. Please check your internet connection and try authorizing again.':
          'Die Verbindung mit Strava konnte nicht abgeschlossen werden. Bitte prüfe deine Internetverbindung und versuche die Autorisierung erneut.',
      'Help Center & Support': 'Hilfecenter & Support',
      'No synced weekly telemetry available yet. Connect to sync your recent runs.':
          'Noch keine synchronisierte Wochentelemetrie verfügbar. Verbinde dich, um deine letzten Läufe zu synchronisieren.',
      'Failed to publish Live Beacon to server. Link was not shared.':
          'Live Beacon konnte nicht auf dem Server veröffentlicht werden. Link wurde nicht geteilt.',
      'Add running shoes in your profile to plan shoe-matched routes.':
          'Füge in deinem Profil Laufschuhe hinzu, um schuhbasierte Routen zu planen.',
      'Illustrative preview loop — open Road Route Planner for turn-by-turn navigation & GPX export.':
          'Illustrativer Vorschau-Rundkurs — öffne den Routenplaner für echte Navigation & GPX-Export.',
      'Open Road Route Planner': 'Straßen-Routenplaner öffnen',
      'Copy summary': 'Zusammenfassung kopieren',
      'Offline': 'Offline',
      'Online': 'Online',
      'REMOVE ADS WITH PLUS': 'WERBUNG MIT PLUS ENTFERNEN ⚡',
      'Failed to calculate route. Please try again.':
          'Route konnte nicht berechnet werden. Bitte erneut versuchen.',
      'Could not load territory overview.':
          'Gebietsübersicht konnte nicht geladen werden.',
      'Could not save auto-pause preference.':
          'Auto-Pause-Einstellung konnte nicht gespeichert werden.',
      'Could not load live segments.':
          'Live-Segmente konnten nicht geladen werden.',
      'Session saved locally, but route sync failed.':
          'Training lokal gespeichert, aber Routensynchronisierung fehlgeschlagen.',
      'PLUS MEMBERSHIP ACTIVE': 'PLUS-MITGLIEDSCHAFT AKTIV',
      'RUNCYRA PLUS': 'RUNCYRA PLUS',
      'Ad-free experience & 2x XP boost active':
          'Werbefreies Erlebnis & 2x XP-Boost aktiv',
      'Upgrade to PRO or ELITE for boutique discounts and recurring rewards.':
          'Upgrade auf PRO oder ELITE für Boutique-Rabatte und wiederkehrende Belohnungen.',
      'Limited offer -80%': 'Zeitlich begrenztes Angebot -80 %',
      'Unlock in Store': 'Im Store freischalten',
      'Help Center': 'Hilfecenter',
      'Support and bug report': 'Support & Fehlerbericht',
      'Need help or hit an issue? We attach a non-personal diagnostics summary (reports: {count}, backup status: {error}).':
          'Benötigst du Hilfe oder ist ein Fehler aufgetreten? Wir fügen eine nicht-personenbezogene Diagnosezusammenfassung bei (Meldungen: {count}, Backup-Status: {error}).',
      'Need help or hit an issue? We attach a non-personal diagnostics summary (reports: {count}).':
          'Benötigst du Hilfe oder ist ein Fehler aufgetreten? Wir fügen eine nicht-personenbezogene Diagnosezusammenfassung bei (Meldungen: {count}).',
      'Report a bug': 'Fehler melden',
      'Frequently Asked Questions (FAQ)': 'Häufig gestellte Fragen (FAQ)',
      'RunCyra — Bug report': 'RunCyra — Fehlerbericht',
      'RunCyra — Support inquiry': 'RunCyra — Supportanfrage',
      'Please describe what happened:': 'Bitte beschreibe, was passiert ist:',
      '--- Diagnostics (non-personal data) ---':
          '--- Diagnose (ohne personenbezogene Daten) ---',
      'Recorded session errors: {count}': 'Erfasste Sitzungsfehler: {count}',
      'Pending backup changes: {pending}':
          'Ausstehende Backup-Änderungen: {pending}',
      'Syncing with Strava or Garmin':
          'Synchronisierung mit Strava oder Garmin',
      'Open Connected Services in Settings and select Strava or Garmin. If your token expired, tap Disconnect and re-authorize access. New workouts are downloaded automatically when you return to the app.':
          'Öffne in den Einstellungen Verbundene Dienste und wähle Strava oder Garmin. Wenn das Token abgelaufen ist, tippe auf Trennen und autorisiere den Zugriff erneut. Neue Trainings werden bei Rückkehr zur App automatisch geladen.',
      'Cloud backup and data restore': 'Cloud-Backup & Datenwiederherstellung',
      'Your workouts and settings are encrypted and backed up to AWS when signed in with Google or Apple. When offline, changes wait in a queue and upload once connection returns.':
          'Deine Trainings und Einstellungen werden bei Anmeldung mit Google oder Apple verschlüsselt in AWS gesichert. Offline warten Änderungen in der Warteschlange und werden bei Verbindung hochgeladen.',
      'Live Beacon and location sharing': 'Live Beacon & Standortfreigabe',
      'A Live Beacon link can only be shared after the session upload is confirmed by the server. Privacy home zones automatically mask start and finish coordinates before sending.':
          'Ein Live-Beacon-Link kann erst geteilt werden, wenn der Upload vom Server bestätigt wurde. Private Heimzonen maskieren Start- und Zielkoordinaten automatisch vor dem Senden.',
      'RunCyra Pro subscription and restore purchases':
          'RunCyra Pro-Abo & Käufe wiederherstellen',
      'Manage your subscription directly in the App Store or Google Play. If Pro benefits do not appear on a new device, use the Restore Purchases button on the subscription screen.':
          'Verwalte dein Abo direkt im App Store oder bei Google Play. Falls Pro-Vorteile auf einem neuen Gerät nicht erscheinen, nutze Käufe wiederherstellen auf dem Abo-Bildschirm.',
      'Account deletion and personal data export (GDPR)':
          'Kontolöschung & Datenexport (DSGVO)',
      'In Settings -> Privacy & Data (GDPR) you can export all your data to JSON or permanently delete your cloud profile and local records after biometric verification.':
          'Unter Einstellungen -> Datenschutz & Daten (DSGVO) kannst du alle Daten als JSON exportieren oder dein Cloud-Profil und lokale Daten nach biometrischer Prüfung dauerhaft löschen.',
      'need {coins} more': 'fehlen noch {coins}',
      'DAILY\nDEAL': 'ANGEBOT\nDES TAGES',
      'ALREADY OWNED': 'BEREITS IM BESITZ',
      'not enough coins yet': 'noch nicht genug Münzen',
      'GEAR POWER': 'AUSRÜSTUNGSKRAFT',
      'PRESTIGE': 'PRESTIGE',
      'COINS': 'MÜNZEN',
      'unlocks gear': 'schaltet Ausrüstung frei',
      'balance': 'Guthaben',
      'RECOMMENDED FOR': 'EMPFOHLEN FÜR',
      'Athlete Focus': 'Athleten-Schwerpunkt',
      'WATCHLIST': 'BEOBACHTET',
      'How much you need to purchase': 'Wie viel dir noch zum Kauf fehlt',
      'COLLECTION BUNDLES': 'KOLLEKTIONS-BUNDLES',
      'Complete the set with a {discount}% discount':
          'Vervollständige das Set mit {discount} % Rabatt',
      'UPGRADES WITHIN REACH': 'UPGRADES IN REICHWEITE',
      'Stronger than what you currently have equipped':
          'Stärker als deine aktuell ausgerüsteten Gegenstände',
      'FRESHLY UNLOCKED': 'FRISCH FREIGESCHALTET',
      'Unlocked by your prestige — you do not own them yet':
          'Durch dein Prestige freigeschaltet — du besitzt sie noch nicht',
      'UNLOCKING SOON': 'BALD FREIGESCHALTET',
      'Next item requires prestige {required} — {missing} more needed':
          'Nächster Gegenstand erfordert Prestige {required} — dir fehlen noch {missing}',
      'ARSENAL JEWELS': 'ARSENAL-JUWELEN',
      'The rarest gear the shop offers': 'Die seltenste Ausrüstung im Shop',
      'Missing {count} · save {savings}':
          'Fehlen {count} · du sparst {savings}',
      'READY TO BUY': 'BEREIT ZUM KAUF',
      'HOLO-BOUTIQUE': 'HOLO-BOUTIQUE',
      'ALL': 'ALLES',
      'SPIKES': 'SPIKES',
      'SPEEDSUITS': 'SPEEDSUITS',
      'BIOMETRICS': 'BIOMETRIE',
      'RECOVERY': 'REGENERATION',
      'PROTOTYPE': 'PROTOTYP',
      'ARSENAL SPECIFICATIONS': 'ARSENAL-SPEZIFIKATIONEN',
      'SPEED': 'TEMPO',
      'WEIGHT': 'GEWICHT',
      'DRAG': 'WIDERSTAND',
      'DURABILITY': 'ZUSTAND',
      'EQUIPPED (TAP TO UNEQUIP)': 'AUSGERÜSTET (ZUM ABLEGEN TIPPEN)',
      'EQUIP FOR RACE': 'FÜR DAS RENNEN AUSRÜSTEN',
      'EQUIPPED': 'AUSGERÜSTET',
      'EQUIP': 'AUSRÜSTEN',
      'Speed: {speed}': 'Geschwindigkeit: {speed}',
      'Equipped: {name}!': 'Ausgerüstet: {name}!',
      'Item purchased and equipped: {name}!':
          'Gegenstand gekauft und ausgerüstet: {name}!',
      'Not enough EC credits! You need {count} more EC.':
          'Nicht genug EC-Guthaben! Dir fehlen {count} EC.',
      'Not enough diamonds! You need {count} more 💎.':
          'Nicht genug Diamanten! Dir fehlen {count} 💎.',
      'Balance: {credits} EC credits': 'Guthaben: {credits} EC-Guthaben',
      'Balance: {gems} diamonds': 'Guthaben: {gems} Diamanten',
      'HEALTHY': 'GESUND',
      'Speed': 'Geschwindigkeit',
      'Endurance': 'Ausdauer',
      'Strength': 'Kraft',
      'Technique': 'Technik',
      'Mental': 'Mental',
      'Energy': 'Energie',
      'Morale': 'Moral',
      'RACE': 'RENNEN',
      'TRAIN': 'TRAINIEREN',
      'SHOP': 'SHOP',
      'STATS': 'STATISTIKEN',
      'Calendar': 'Kalender',
      'Sponsor': 'Sponsor',
      'Achievements': 'Erfolge',
      'Full Stats': 'Vollständige Statistiken',
      'Daily Challenges': 'Tägliche Herausforderungen',
      'Lightning Reflex': 'Blitzreflex',
      'Full Send': 'Vollgas',
      'Clean Start': 'Sauberer Start',
      '+{xp} XP': '+{xp} XP',
      '⚡ PERSONAL BEST': '⚡ PERSÖNLICHE BESTLEISTUNG',
      '🌍 WORLD RECORD': '🌍 WELTREKORD',
      '1st': '1.',
      '2nd': '2.',
      '3rd': '3.',
      '{n}th': '{n}.',
      'RT {time}s': 'RZ {time} s',
      '+{points} pts': '+{points} Pkt.',
      'Gym': 'Fitnessstudio',
      'Biomechanics Lab': 'Biomechanik-Labor',
      'Coach Office': 'Trainerbüro',
      'Nutrition Center': 'Ernährungszentrum',
      'Travel Office': 'Reisebüro',
      'Media Center': 'Medienzentrum',
      'Sprint Intervals': 'Sprintintervalle',
      'Tempo Run': 'Tempolauf',
      'Weights & Gym': 'Gewichte & Fitness',
      'Technique Drills': 'Technikübungen',
      'Recovery Session': 'Regenerationseinheit',
      'Speed +60%': 'Geschwindigkeit +60 %',
      'Endurance +70%': 'Ausdauer +70 %',
      'Strength +70%': 'Kraft +70 %',
      'Technique +70%': 'Technik +70 %',
      'All stats +5%': 'Alle Werte +5 %',
      '{n} energy': '{n} Energie',
      '{n} coins': '{n} Münzen',
      'Prestige Level': 'Prestige-Stufe',
      'National Rank': 'Nationaler Rang',
      'Fan Count': 'Anzahl Fans',
      'Season': 'Saison',
      'NOTIFICATION CENTER': 'BENACHRICHTIGUNGSZENTRALE',
      'Invitation: Zurich Diamond League': 'Einladung: Diamond League Zürich',
      '2 hours ago': 'Vor 2 Stunden',
      'You have been seeded in lane 4 of the Men\'s 100m Final.':
          'Du wurdest auf Bahn 4 im 100m-Finale der Männer gesetzt.',
      'WADA Pass: Negative Test': 'WADA Pass: Negativer Test',
      'Yesterday': 'Gestern',
      'Out-of-competition test clear. Hematocrit stable at 44.2%.':
          'Trainingskontrolle ohne Befund. Hämatokrit stabil bei 44,2 %.',
      'Sponsorship Bonus Credited': 'Sponsorenprämie gutgeschrieben',
      '2 days ago': 'Vor 2 Tagen',
      '+15,000 EC for achieving marketing milestone.':
          '+15.000 EC für das Erreichen eines Marketing-Meilensteins.',
      'SPECIALIST STAFF ROSTER': 'SPEZIALISTEN-TRAINERSTAB',
      '+24% SYNERGY': '+24% SYNERGIE',
      'Head Sprint Coach': 'Sprint-Cheftrainerin',
      '+8% Explosive block start': '+8% Explosivität aus den Blöcken',
      'Physiotherapist & Recovery': 'Physiotherapeut & Regeneration',
      '-15% Hamstring injury risk': '-15% Risiko für Oberschenkelverletzungen',
      'Sports Nutritionist': 'Sporternährungsberaterin',
      '+12% Glycogen replenishment rate': '+12% Glykogen-Wiederauffüllrate',
      'Biomechanics & AI Data Analyst': 'Biomechanik & KI-Datenanalyst',
      '+4% Flight phase efficiency': '+4% Effizienz der Flugphase',
      'WADA BIOLOGICAL PASSPORT (ABP)': 'BIOLOGISCHER WADA-PASS (ABP)',
      'Athlete enrolled in RTP testing registry. All biological parameters demonstrate stable physiological profile without anomalies.':
          'Athlet im RTP-Testpool registriert. Alle biologischen Parameter zeigen ein stabiles physiologisches Profil ohne Anomalien.',
      'HEMATOCRIT': 'HÄMATOKRIT',
      'Normal: 39-50%': 'Norm: 39-50 %',
      'RETICULOCYTES': 'RETIKULOZYTEN',
      'Normal: 0.5-1.5%': 'Norm: 0,5-1,5 %',
      'OFF-SCORE': 'OFF-SCORE',
      'Normal: < 103': 'Norm: < 103',
      'Clean record generates +25% sponsorship reputation bonus on all winnings.':
          'Eine saubere Weste bringt +25 % Sponsoren-Reputationsbonus auf alle Gewinne.',
      'World Rank #1 • Olympic Champion': 'Weltrangliste #1 • Olympiasieger',
      'GENETIC & PHYSIOLOGICAL PROFILE': 'GENETISCHES & PHYSIOLOGISCHES PROFIL',
      'Genotype ACTN3': 'Genotyp ACTN3',
      'RR (Fast-twitch homozygote)': 'RR (Homozygot für schnelle Muskelfasern)',
      'Fast-twitch ratio': 'Anteil schneller Muskelfasern',
      '78.4% Type IIx / IIa': '78,4 % Typ IIx / IIa',
      'VO2max capacity': 'VO2max-Kapazität',
      '68.2 ml/kg/min': '68,2 ml/kg/min',
      'Max stride frequency': 'Maximale Schrittfrequenz',
      '4.88 Hz': '4,88 Hz',
      'CAREER HQ': 'KARRIERE-HAUPTQUARTIER',
      'DNA: ACTN3 RR Fast-twitch fibers': 'DNA: ACTN3 RR Schnelle Muskelfasern',
      'NEXT MEET: ZURICH DIAMOND LEAGUE':
          'NÄCHSTES MEETING: DIAMOND LEAGUE ZÜRICH',
      'Weltklasse Zurich • Men\'s 100m Final':
          'Weltklasse Zürich • 100m-Finale Männer',
      'ENTER': 'BEITRETEN',
      'SUPPORT TEAM': 'TRAINERSTAB',
      '4/4 Specialists': '4/4 Spezialisten',
      '+24% Team synergy': '+24% Team-Synergie',
      'WADA PASSPORT': 'WADA-PASS',
      '100% Clean': '100% Sauber',
      '+25% Sponsor bonus': '+25% Sponsorenbonus',
      'QUICK MODULE ACCESS': 'SCHNELLZUGRIFF AUF MODULE',
      'Shoe Lab': 'Spike-Labor',
      'Holo Boutique': 'Holo-Boutique',
      'Decathlon Center': 'Zehnkampf-Zentrum',
      'Wealth Vault': 'Vermögenstresor',
      'DIAMOND': 'DIAMANT',
      'WORLD': 'WELTKLASSE',
      'CONTINENTAL': 'KONTINENTAL',
      'NATIONAL': 'NATIONAL',
      'REGIONAL': 'REGIONAL',
      'LOCAL': 'LOKAL',
      'SEMI-FINAL': 'HALBFINALE',
      'FINAL': 'FINALE',
      'Weather: Clear': 'Klar',
      'Weather: Rainy': 'Regnerisch',
      'Weather: Cold': 'Kalt',
      'Weather: Hot & Humid': 'Heiß & Schwül',
      'Weather: Night Session': 'Abendsession',
      'Weather: Overcast': 'Bedeckt',
      'Weather: Windy': 'Windig',
      'Load': 'Belastung',
      'RACE READY': 'RENNBEREIT',
      'BELOW PEAK': 'UNTER BESTFORM',
      'LOW ENERGY': 'WENIG ENERGIE',
      'INJURED — RACE RISK': 'VERLETZT — RENNRISIKO',
      'Injury: Minor': 'Leicht',
      'Injury: Moderate': 'Mäßig',
      'Injury: Major': 'Schwer',
      'Injury: Career-Threatening': 'Karrieregefährdend',
      'Inside/Outside — blind on bends':
          'Innen/Außen — eingeschränkte Sicht in Kurven',
      'Prime draw — centre': 'Ideallos — Mitte',
      'Mid-pack view': 'Mittelfeld-Perspektive',
      '3D STADIUM & LANE TACTICS (LANE {lane})':
          '3D-STADION & BAHNTAKTIK (BAHN {lane})',
      '3D RELAY EXCHANGE KINEMATICS': '3D-KINEMATIK DES STAFFELWECHSELS',
      '3D HURDLE CLEARANCE KINEMATICS': '3D-HÜRDENÜBERQUERUNGS-KINEMATIK',
      '3D OLYMPIC STADIUM & LANE TACTICS (LANE {lane})':
          '3D-OLYMPIASTADION & BAHNTAKTIK {lane}',
      '3D RELAY EXCHANGE ZONE & SPRINT KINEMATICS':
          '3D-WECHSELZONE & STAFFEL-KINEMATIK',
      '3D HURDLE TRAJECTORY & FLIGHT KINEMATICS':
          '3D-HÜRDENTRAJEKTORIE & FLUGKINEMATIK',
      'Energy below 50 — expect a significant performance penalty.':
          'Energie unter 50 — erwarte einen deutlichen Leistungsabfall.',
      'Energy below 50 — expect a mild performance penalty.':
          'Energie unter 50 — erwarte einen leichten Leistungsabfall.',
      'Overtraining load detected — muscles are fatigued.':
          'Übertraining festgestellt — Muskeln sind ermüdet.',
      'Tailwind of +{wind} m/s — great for fast times, times may be wind-assisted.':
          'Rückenwind von +{wind} m/s — super für schnelle Zeiten, evtl. windunterstützt.',
      'Headwind of {wind} m/s — expect slower times than usual.':
          'Gegenwind von {wind} m/s — erwarte langsamere Zeiten als üblich.',
      'This is {round} — top 2 qualify. Give it everything!':
          'Dies ist {round} — die besten 2 qualifizieren sich. Gib alles!',
      'Racing while injured carries re-injury risk. Consider resting.':
          'Ein Start im verletzten Zustand birgt Verletzungsrisiken. Ruhe erwägen.',
      '100m Sprint': '100m Sprint',
      'Long Jump': 'Weitsprung',
      'Shot Put': 'Kugelstoßen',
      'High Jump': 'Hochsprung',
      '400m Dash': '400m Lauf',
      '110m Hurdles': '110m Hürden',
      'Discus Throw': 'Diskuswurf',
      'Pole Vault': 'Stabhochsprung',
      'Javelin Throw': 'Speerwurf',
      '1500m Run': '1500m Lauf',
      '100m Hurdles': '100m Hürden',
      '200m Dash': '200m Lauf',
      '800m Run': '800m Lauf',
      'Loaded historic profile: {title}':
          'Historisches Profil geladen: {title}',
      'Enter mark in ({unit}):': 'Neue Leistung eingeben ({unit}):',
      'e.g. 10.45 or 4:18.20': 'z.B. 10.45 oder 4:18.20',
      'e.g. 7.85': 'z.B. 7.85',
      'Projected points:': 'Prognostizierte Punkte:',
      '{pts} pts': '{pts} Pkt.',
      'Save Result': 'Ergebnis speichern',
      'CHAMPIONSHIP DECATHLON': 'MEISTERSCHAFTS-ZEHNKAMPF',
      'CHAMPIONSHIP HEPTATHLON': 'MEISTERSCHAFTS-SIEBENKAMPF',
      'Historic Presets': 'Historische Vorlagen',
      'Decathlon (Men · 10 events)': 'Zehnkampf (Männer · 10 Disz.)',
      'Heptathlon (Women · 7 events)': 'Siebenkampf (Frauen · 7 Disz.)',
      'TOTAL SCORE (WORLD ATHLETICS)': 'GESAMTPUNKTE (WORLD ATHLETICS)',
      'DAY 1': 'TAG 1',
      'DAY 2': 'TAG 2',
      '{pct}% of total': '{pct}% des Gesamten',
      'Target of {target} pts is already surpassed by current marks!':
          'Ziel von {target} Pkt. ist mit aktuellen Leistungen bereits übertroffen!',
      'Target of {target} pts is reached ahead of schedule!':
          'Zielmarke von {target} Pkt. vorzeitig erreicht!',
      'To surpass {target} pts, you need {mark} or faster in the final {event}.':
          'Um {target} Pkt. zu übertreffen, benötigst du im abschließenden {event} eine Zeit von {mark} oder schneller.',
      'TARGET POINT PROJECTION': 'ZIELPUNKTE-PROJEKTION',
      'COMBINED EVENTS BALANCE DIAGNOSTICS': 'MEHRKAMPF-BALANCE-DIAGNOSE',
      'Track & Hurdles': 'Lauf & Hürden',
      'Jumps': 'Sprünge',
      'Throws': 'Würfe & Stöße',
      '3D JUMP KINEMATICS & BALLISTICS': '3D-SPRUNGKINEMATIK & BALLISTIK',
      'Simulate center of mass, crossbar clearance, mat impact, and kinetic energy':
          'Schwerpunktkurve, Lattenüberquerung, Mattenaufprall und kinetische Energie simulieren',
      'DAY 1: PERFORMANCES & POINTS': 'TAG 1: LEISTUNGEN & PUNKTE',
      'DAY 2: PERFORMANCES & POINTS': 'TAG 2: LEISTUNGEN & PUNKTE',
      'Subtotal: {pts} pts': 'Zwischensumme: {pts} Pkt.',
      'Mark: {mark}': 'Ergebnis: {mark}',
      '3D Event Biomechanics': '3D-Biomechanik der Disziplin',
      '3D BALLISTIC TRAJECTORY: {event}':
          '3D-BALLISTISCHE TRAJEKTORIE: {event}',
      'Historic Profiles & Combined Benchmarks':
          'Historische Profile & Mehrkampf-Benchmarks',
      '9,026 pts (First human in history over 9,000 pts)':
          '9.026 Pkt. (Erster Mensch der Geschichte über 9.000 Pkt.)',
      '9,039 pts (Olympic record and sprint dominance)':
          '9.039 Pkt. (Olympischer Rekord und Sprint-Dominanz)',
      '7,013 pts (Peak women\'s heptathlon)':
          '7.013 Pkt. (Spitzenleistung im Frauen-Siebenkampf)',
      'SHOE LAB & CARBON FORGE': 'SPIKE-LABOR & CARBON-SCHMIEDE',
      'Carbon plate rigidity: {pct}%': 'Carbonplatten-Steifigkeit: {pct}%',
      'ENERGY RETURN': 'ENERGIE-RÜCKGABE',
      'SPIKE PINS': 'DORNEN',
      'CARBON PLATE RIGIDITY': 'CARBONPLATTEN-STEIFIGKEIT',
      'SPIKE PIN CONFIGURATION': 'DORNEN-KONFIGURATION',
      '3D FOOT STRIKE & OUTSOLE BIOMECHANICS':
          '3D-FUSSAUFSATZ & AUSSENSOHLEN-BIOMECHANIK',
      'STRIKE MAP': 'AUFSATZ-KARTE',
      '3D EXPLODED MODEL': '3D-EXPLOSIONSZEICHNUNG',
      'Prototype "{name}" has been forged for competition!':
          'Prototyp \'{name}\' wurde für den Wettkampf geschmiedet!',
      'FORGE CUSTOM SPIKES': 'EIGENE SPIKES SCHMIEDEN',
      'Ceramic Pyramid (6mm Dry)': 'Keramik-Pyramide (6 mm trocken)',
      'Steel Needle (9mm Wet)': 'Stahlnadel (9 mm nass)',
      'Titanium OmniShark (7mm Spring)': 'Titan-OmniShark (7 mm Federung)',
      'Cross Country (12mm Mud)': 'Crosslauf-Dorn (12 mm Schlamm)',
      '{completed} / {total} MEETS COMPLETED':
          '{completed} / {total} MEETINGS ABGESCHLOSSEN',
      'Rest Week': 'Ruhewoche',
      'ROUND': 'RUNDE',
      'EVENT': 'DISZIPLIN',
      'WEEK': 'WOCHE',
      'ATHLETE STATISTICS': 'ATHLETENSTATISTIKEN',
      'Statistics reflect the living performance identity of your athlete. Every second and watt from real training counts here.':
          'Statistiken spiegeln die lebendige Leistungsidentität deines Athleten wider. Jede Sekunde und jedes Watt aus dem echten Training zählt.',
      '#{rank} National': '#{rank} national',
      '{count} Fans': '{count} Fans',
      'ABILITY PROFILE': 'FÄHIGKEITSPROFIL',
      'SKILL LEVELS & EXPERIENCE': 'FÄHIGKEITSSTUFEN & ERFAHRUNG',
      'PERSONAL BESTS': 'PERSÖNLICHE BESTLEISTUNGEN',
      'TIME / MARK': 'ZEIT / WEITE',
      'CAREER TOTALS': 'KARRIEREBILANZ',
      'Races': 'Rennen',
      'Wins': 'Siege',
      'Podiums': 'Podestplätze',
      'National': 'National',
      'World': 'Welt',
      'Fans': 'Fans',
      '3D MUSCLE ATLAS & GYM BREAKDOWN': '3D-MUSKELATLAS & GYM-ANALYSE',
      '3D muscle breakdown, real-time activation, MyGrowth academy & exercise biomechanics.':
          '3D-Muskelanalyse, Echtzeit-Aktivierung, MyGrowth-Akademie & Übungsbiomechanik.',
      'OPEN': 'ÖFFNEN',
      '3D START BLOCKS & REACTION TIME': '3D-STARTBLÖCKE & REAKTIONSZEIT',
      'Pedal angle setup, strain gauge force in blocks & reaction start.':
          'Pedalwinkeleinstellung, Kraftmessung in Blöcken & Reaktionsstart.',
      'TEST': 'TESTEN',
      '3D OLYMPIC START BLOCKS & REACTION RIG':
          '3D-OLYMPISCHE STARTBLÖCKE & REAKTIONS-RIG',
      'INJURY!': 'VERLETZUNG!',
      'SESSION COMPLETE': 'TRAINING BEENDET',
      'Physio & Recovery': 'Physio & Regeneration',
      'Race Simulation': 'Rennsimulation',
      'High-intensity 30m × 10 repeats on the track. Peak speed stimulus.':
          'Hochintensive 10 × 30 m auf der Bahn. Maximaler Schnelligkeitsreiz.',
      '30-minute aerobic run at 75% effort. Builds race endurance.':
          '30-minütiger aerober Lauf bei 75 % Belastung. Baut Rennausdauer auf.',
      'Lower body compound lifts (squats, power cleans, deadlifts).':
          'Grundübungen für den Unterkörper (Kniebeugen, Umsetzen, Kreuzheben).',
      'A/B drills, wicket runs, block starts with coach feedback.':
          'A/B-Drills, Minihürdenläufe, Blockstarts mit Trainer-Feedback.',
      'Deep tissue massage and cryotherapy. Restores morale and reduces injury risk.':
          'Tiefengewebsmassage und Kryotherapie. Stellt Moral wieder her und senkt Verletzungsrisiko.',
      'Full race effort with video analysis. Balanced gains across all stats.':
          'Voller Renneinsatz mit Videoanalyse. Ausgewogener Zuwachs in allen Werten.',
      '+{energy} energy': '+{energy} Energie',
      '-{energy} energy': '-{energy} Energie',
      '+{risk}% risk': '+{risk} % Risiko',
      '{risk}% risk': '{risk} % Risiko',
      'AVAILABLE DEALS': 'VERFÜGBARE ANGEBOTE',
      'No Sponsor': 'Kein Sponsor',
      '+{coins}🪙/week': '+{coins} 🪙/Woche',
      'Common equipment only': 'Nur gewöhnliche Ausrüstung',
      'Rare equipment access': 'Zugang zu seltener Ausrüstung',
      'Epic + Championship equipment': 'Epische & Meisterschaftsausrüstung',
      'A local athletics equipment company. Good first deal to kickstart your profile.':
          'Ein lokaler Sportausrüster. Guter erster Deal zum Start deines Profils.',
      'A recognised national brand. Media coverage and better gear included.':
          'Eine anerkannte nationale Marke. Medienpräsenz und bessere Ausrüstung inklusive.',
      'Elite global sponsorship. Championship gear, media tours, full backing.':
          'Elite-Sponsoring weltweit. Meisterschaftsausrüstung, Medientouren, volle Unterstützung.',
      '{fans} fans': '{fans} Fans',
      'PROMOTED': 'AUFGESTIEGEN',
      'RELEGATED': 'ABGESTIEGEN',
      'Moving up to {tier}': 'Aufstieg in {tier}',
      'Dropping to {tier}': 'Abstieg in {tier}',
      'Staying in {tier}': 'Verbleib in {tier}',
      'SEASON STATS': 'SAISONSTATISTIKEN',
      'MEETS': 'MEETINGS',
      'PODIUMS': 'PODESTPLÄTZE',
      'FANS GAINED': 'FANS GEWONNEN',
      'PB SET': 'NEUE PB',
      'NEXT TIER': 'NÄCHSTE STUFE',
      'YES': 'JA',
      'NO': 'NEIN',
      'SEASON BONUSES': 'SAISONBONI',
      'Coin Bonus': 'Münzbonus',
      'Promotion Bonus': 'Aufstiegsbonus',
      '+50% XP applied': '+50 % XP angewendet',
      'of {total}': 'von {total}',
      'PEAK SPEED': 'SPITZENTEMPO',
      'LEGAL': 'REGELKONFORM',
      'ILLEGAL': 'NICHT REGELKONFORM',
      'NATIONAL RANK': 'NATIONALER RANG',
      'WORLD RANK': 'WELTRANGLISTE',
      'RANKING PTS': 'RANGLISTENPUNKTE',
      'GAINS': 'BELOHNUNGEN',
      'LEVEL UPS': 'LEVEL-UPS',
      'SLIT-SCAN 1000 FPS': 'SLIT-SCAN 1000 FPS',
      'HEAVY SOIL TRACK': 'SCHWERE ASCHEBAHN',
      'LIGHT CLAY SCUFF': 'LEICHTE ASCHE',
      'Aero Drag Penalty': 'Luftwiderstandsnachteil',
      'Fabric Wear Factor': 'Textilabnutzungsfaktor',
      'Spike Scuffs': 'Spike-Kratzer',
      '{count} count': '{count} Treffer',
      'DIVISION RIVALS': 'DIVISIONS-RIVALEN',
      'Complete your first meet to unlock division rivals.':
          'Schließe dein erstes Meeting ab, um Divisions-Rivalen freizuschalten.',
      'No division rivals yet. Complete a meet to spark personal rivalries.':
          'Noch keine Divisions-Rivalen. Bestreite ein Meeting, um Duelle zu entfachen.',
      '{name} is your closest rival in {event}. Track your head-to-head times and point gap.':
          '{name} ist dein engster Rivale in {event}. Verfolge Zeiten und Punkteabstand.',
      '{n} rival|{n} rivals': '{n} Rivale|{n} Rivalen',
      '{n} win|{n} wins': '{n} Sieg|{n} Siege',
      'WINS': 'SIEGE',
      'Leading by {gap}': 'Führung um {gap}',
      'Trailing by {gap}': 'Rückstand um {gap}',
      'Rankings are calculated from personal bests against World Athletics standards. Wind-assisted marks are excluded.':
          'Ranglisten basieren auf persönlichen Bestzeiten nach World-Athletics-Standards. Windunterstützte Werte werden ausgeschlossen.',
      '{wins} wins · #{rank} National': '{wins} Siege · #{rank} National',
      '-{gap}s lead': '-{gap}s Vorsprung',
      '+{gap}s behind': '+{gap}s Rückstand',
      'Rank #{pos} in division · #{rank} National':
          'Rang #{pos} in der Division · #{rank} National',
      'PERSONAL BEST (PB)': 'PERSÖNLICHE BESTLEISTUNG (PB)',
      'SEASON WINS': 'SAISONSIEGE',
      'RIVALRY HEAT': 'RIVALITÄTS-HITZE',
      'Quads (Thighs)': 'Quadrizeps (Oberschenkel)',
      'Accumulated stress from hill sprints and interval reps.':
          'Angestauter Stress von Bergsprints und Intervallen.',
      'Hamstrings': 'Beinbeuger (Hamstrings)',
      'Tightness from high-velocity sprints and rapid deceleration.':
          'Verkürzung durch Höchstgeschwindigkeitssprints und Abbremsphasen.',
      'Calf Muscles': 'Wadenmuskulatur',
      'Stiffness from cadence drills and light tempo runs.':
          'Steifheit aus Kadenzeinheiten und flotten Tempoläufen.',
      'Achilles Tendons': 'Achillessehnen',
      'Critical overload zone from transitioning to carbon-plated spikes.':
          'Kritische Überlastungszone beim Wechsel auf Carbon-Spikes.',
      'INHALE': 'EINATMEN',
      'SLOW INHALE...': 'LANGSAM EINATMEN...',
      'PREPARE TO EXHALE': 'AUF AUSATMEN VORBEREITEN',
      'HOLD DURING EXHALE': 'BEIM AUSATMEN HALTEN',
      'EXHALE & RELEASE!': 'AUSATMEN & ENTSPANNEN!',
      'MAINTAIN TENSION': 'SPANNUNG HALTEN',
      'Treatment successful! {muscle} released. Injury risk reduced by 15%!':
          'Behandlung erfolgreich! {muscle} gelockert. Verletzungsrisiko um 15 % gesenkt!',
      'PHYSIO REHAB CENTER': 'PHYSIO-REHA-ZENTRUM',
      'ATHLETE ANATOMICAL MAP': 'ANATOMISCHE ATHLETEN-KARTE',
      'Tap any muscle zone above to begin targeted massage therapy.':
          'Tippe oben auf eine Muskelzone, um die Massage zu starten.',
      'PHYSIO & MUSCLE RELEASE': 'PHYSIO & MUSKELENTSPANNUNG',
      'Acute muscle tension:': 'Akute Muskelspannung:',
      'MUSCLE FULLY REHABILITATED!': 'MUSKEL VOLLSTÄNDIG REHABILITIERT!',
      'Excellent recovery. You can select another tense muscle from the map.':
          'Hervorragend. Du kannst einen weiteren verspannten Muskel wählen.',
      'Ready for Massage Therapy': 'Bereit für Massagetherapie',
      'Synchronize your breath with targeted pressure strokes to flush accumulated lactic acid.':
          'Synchronisiere deinen Atem mit gezieltem Druck, um Laktat abzubauen.',
      'START TREATMENT': 'BEHANDLUNG STARTEN',
      'TAP IN RELEASE ZONE (EXHALE)':
          'IN DER ENTSPANNUNGSZONE TIPPEN (AUSATMEN)',
      'P2P Wager Duels': 'P2P-Wettduelle',
      'SOCIALFI 3.0 & P2P WAGER DUELS': 'SOCIALFI 3.0 & P2P-WETTDUELLE',
      'Challenge community rivals to GET token wager duels. To eliminate cheating, every completed race undergoes military-grade cryptographic anti-cheat telemetry verification.':
          'Fordere Community-Rivalen zu GET-Token-Duellen heraus. Um Betrug auszuschließen, durchläuft jeder Lauf einen militärischen kryptografischen Anti-Cheat-Scan.',
      'ACTIVE DUELS': 'AKTIVE DUELLE',
      'COINS WON': 'GEWONNENE MÜNZEN',
      'ANTI-CHEAT SCORE': 'ANTI-CHEAT SCORE',
      'ACTIVE DUELS & WAGERS': 'AKTIVE DUELLE & WETTEN',
      'Distance: {distance} | Metric: {metric}':
          'Distanz: {distance} | Metrik: {metric}',
      'CHALLENGE STATUS': 'STATUS DER HERAUSFORDERUNG',
      'Awaiting your confirmation': 'Wartet auf deine Ergebnisbestätigung',
      'Opponent completed race': 'Gegner hat Lauf beendet',
      'Awaiting your race': 'Wartet auf deinen Lauf',
      'Unconfirmed': 'Unbestätigt',
      'VERIFY & EVALUATE': 'VERIFIZIEREN & AUSWERTEN',
      'NOT RUN YET': 'NOCH NICHT GELAUFEN',
      'ANTI-CHEAT TELEMETRY AUDIT': 'ANTI-CHEAT-TELEMETRIE-AUDIT',
      'Verifying route, cadence, and GPS satellite consistency for the duel with {opponent}.':
          'Überprüfe Route, Trittfrequenz und GPS-Satellitenkonsistenz für das Duell mit {opponent}.',
      'DUEL VERIFIED SUCCESSFULLY': 'DUELL ERFOLGREICH VERIFIZIERT',
      'Cryptographic telemetry for {opponent} and your performance has been 100% verified with zero anomalies.':
          'Kryptografische Telemetrie für {opponent} und deine eigene Leistung wurde zu 100 % ohne Auffälligkeiten verifiziert.',
      'Route distance:': 'Streckenlänge:',
      'Your time (Verified):': 'Deine Zeit (Verifiziert):',
      'WAGER PAYOUT:': 'WETTGEWINN:',
      'CLAIM PAYOUT & CLOSE': 'GEWINN EINLÖSEN & SCHLIESSEN',
      'Time (Pace)': 'Zeit (Pace)',
      'Elevation Gain': 'Höhenmeter',
      'Max Speed': 'Höchstgeschwindigkeit',
      'DIAMOND LEAGUE CIRCUIT': 'DIAMOND-LEAGUE-SERIE',
      'DIAMOND TROPHY RACE': 'KAMPF UM DIE DIAMANT-TROPHÄE',
      'QUALIFIED FOR BRUSSELS FINAL ({pts} PTS)':
          'QUALIFIZIERT FÜRS BRÜSSELER FINALE ({pts} PKT)',
      '{pts} pts needed to qualify': 'Noch {pts} Pkt zur Qualifikation nötig',
      'SEASON MEETS': 'MEETINGS DER SAISON',
      'UPCOMING': 'DEMNÄCHST',
      'Recovered Energy': 'Wiederhergestellte Energie',
      '{current}/100 energy now': '{current}/100 Energie jetzt',
      'Sponsor Payout': 'Sponsorenauszahlung',
      'Weekly contract earnings': 'Einnahmen aus wöchentlichen Verträgen',
      'Training Progress': 'Trainingsfortschritt',
      'Your athlete kept training': 'Dein Athlet hat weiter trainiert',
      'Injury Healed': 'Verletzung verheilt',
      'Fully recovered and ready': 'Vollständig erholt und bereit',
      'Injury Treatment': 'Verletzungsbehandlung',
      'Recovery continued while away':
          'Erholung lief während der Abwesenheit weiter',
      'Fan Base': 'Fanbasis',
      '{total} total fans': '{total} Fans insgesamt',
      'Weeks Advanced': 'Vergangene Wochen',
      'Currently in Week {week} of season':
          'Aktuell in Woche {week} der Saison',
      'Less than an hour': 'Weniger als eine Stunde',
      '{n} hour|{n} hours': '{n} Stunde|{n} Stunden',
      '{n} day|{n} days': '{n} Tag|{n} Tage',
      'CONTINUE': 'WEITER',
      'QUANTUM DUELS AGAINST YOUR BEST SELF':
          'QUANTENDUELLE GEGEN DEIN BESTES ICH',
      'Holographic shadow duel lets you race real-time against your Personal Best (PB) ghost or an AI-generated pacer.':
          'Mit dem holografischen Schattenduel kannst du in Echtzeit gegen den Geist deiner persönlichen Bestleistung (PB) oder einen KI-Schrittmacher antreten.',
      'HOLOGRAPHIC DUEL COCKPIT': 'HOLOGRAFISCHES DUELL-COCKPIT',
      'READY': 'BEREIT',
      'LIVE BATTLE': 'LIVE-KAMPF',
      'GAP TO SHADOW': 'ABSTAND ZUM SCHATTEN',
      'DUEL TIME: {time}': 'DUELLZEIT: {time}',
      'DUEL SPEED CONTROL PANEL (SIMULATION)':
          'DUELL-GESCHWINDIGKEITSSTEUERUNG (SIMULATION)',
      'Adjust your running speed and cadence to test shadow reactions and cyber coach feedback.':
          'Passe deine Laufgeschwindigkeit und Schrittfrequenz an, um Schattenreaktionen und Cyber-Coach-Feedback zu testen.',
      'Your Running Speed': 'Deine Laufgeschwindigkeit',
      'AI Shadow Speed (PB)': 'KI-Schattengeschwindigkeit (PB)',
      'CYBERNETIC COACH - AUDIO TELEMETRY LOG':
          'KYBERNETISCHER COACH - AUDIO-TELEMETRIE-LOG',
      'END SHADOW DUEL': 'SCHATTENDUELL BEENDEN',
      'ACTIVATE HOLOGRAM & START': 'HOLOGRAMM AKTIVIEREN & STARTEN',
      '🤖 CYBER COACH: Run started! AI shadow holds strict 4:41/km pace.':
          '🤖 CYBER-COACH: Lauf gestartet! KI-Schatten hält striktes Tempo von 4:41/km.',
      '🤖 CYBER COACH: Personal best (PB) hologram activated!':
          '🤖 CYBER-COACH: Hologramm der persönlichen Bestzeit (PB) aktiviert!',
      '🤖 COACH: Trailing by {meters}m! Increase cadence to 182, drive with knees and align aerodynamically.':
          '🤖 COACH: Du liegst {meters}m zurück! Erhöhe die Schrittfrequenz auf 182, ziehe die Knie hoch und laufe aerodynamisch.',
      '🤖 COACH: Excellent, shadow in sight! Surge by 0.5 km/h to break its lactate threshold.':
          '🤖 COACH: Ausgezeichnet, Schatten in Sicht! Beschleunige um 0,5 km/h, um seine Laktatschwelle zu knacken.',
      '🤖 COACH: Incredible! Leading by {meters}m. Hold the rhythm, your anaerobic zone is stable.':
          '🤖 COACH: Unglaublich! Du führst mit {meters}m. Halte den Rhythmus, deine anaerobe Zone ist stabil.',
      '🤖 COACH: Running stride for stride! Mental grit will decide the final kilometer.':
          '🤖 COACH: Ihr lauft Schritt für Schritt! Mentale Stärke wird den letzten Kilometer entscheiden.',
      'EKG Guild Boss Raid': 'EKG-Gilden-Boss-Raid',
      'CARDIO GUILD RAID ARENA': 'KARDIO-GILDEN-RAID-ARENA',
      'Defeat cybernetic bosses with cooperative training. Zone 5 running (anaerobic threshold) triggers Critical Strikes. Monitor live ECG telemetry from guild runners.':
          'Besiege kybernetische Bosse durch kooperatives Training. Laufen in Zone 5 (anaerobe Schwelle) löst kritische Treffer aus. Überwache Live-EKG-Telemetrie von Gildenläufern.',
      'EXECUTE MANUAL RUNNER STRIKE': 'MANUELLEN LÄUFER-ANGRIFF AUSFÜHREN',
      'GUILD LIVE TELEMETRY (ECG PULSES)': 'GILDEN-LIVE-TELEMETRIE (EKG-PULSE)',
      'WEEKEND GUILD RAID': 'WOCHENEND-GILDEN-RAID',
      'SMOG DRAGON (CYBERNETIC)': 'SMOG-DRACHE (KYBERNETISCH)',
      'Remaining HP: {curr} / {max}': 'Verbleibende HP: {curr} / {max}',
      'BOSS HEALTH POOL:': 'BOSS-GESUNDHEITSPOOL:',
      '{name} CRIT! -{dmg}': '{name} KRIT! -{dmg}',
      'BOSS RESET - REVIVED!': 'BOSS-RESET - WIEDERBELEBT!',
      'YOUR RUN STRIKE! -{dmg}': 'DEIN LAUFANGRIFF! -{dmg}',
      'ZONE {zone}': 'ZONE {zone}',
      'Damage: {dmg} DMG': 'Schaden: {dmg} DMG',
      'Me (Runner)': 'Ich (Läufer)',
      '3D Guild Fortress': '3D-Gildenfestung',
      'CYBERNETIC HAVEN & GUILD COOPERATION':
          'KYBERNETISCHE ZUFLUCHT & GILDENKOOPERATION',
      'Your guild fortress is powered by total team kilometers. Donate your Stamina points to upgrade defensive and financial structures.':
          'Deine Gildenfestung wird durch die Gesamtkilometer des Teams angetrieben. Spende deine Ausdauerpunkte, um defensive und finanzielle Gebäude aufzuwerten.',
      'GUILD BASE TACTICAL GRID': 'TAKTIKRASTER DER GILDENBASIS',
      'CAMPUS LEVEL: V': 'CAMPUS-STUFE: V',
      'Tap any structure on the grid to inspect and upgrade':
          'Tippe auf ein Gebäude im Raster, um es zu prüfen und aufzuwerten',
      'MY STAMINA POINTS': 'MEINE AUSDAUERPUNKTE',
      'GUILD KILOMETERS': 'GILDENKILOMETER',
      'COMMAND TERMINAL: {name}': 'KOMMANDOTERMINAL: {name}',
      'LEVEL': 'STUFE',
      'Structure upgrade cost': 'Gebäude-Upgrade-Kosten',
      '{cost} Stamina points': '{cost} Ausdauerpunkte',
      'UPGRADE': 'UPGRADE',
      '🏰 Structure {name} upgraded to Level {level}!':
          '🏰 Gebäude {name} erfolgreich auf Stufe {level} aufgewertet!',
      '⚠️ Insufficient Stamina points to upgrade this structure!':
          '⚠️ Nicht genügend Ausdauerpunkte, um dieses Gebäude aufzuwerten!',
      'Cryo-Chamber (Recovery)': 'Kryokammer (Erholung)',
      'Accelerates muscle HRV recovery by 15% after heavy workouts.':
          'Beschleunigt die HRV-Erholung der Muskeln nach harten Einheiten um 15%.',
      'Cardio Pulse Generator': 'Kardio-Pulsgenerator',
      'Multiplies guild XP earned during aerobic running by 1.25x.':
          'Multipliziert im aeroben Lauf verdiente Gilden-EP mit 1,25x.',
      'Anti-Cheat Gate': 'Anti-Cheat-Tor',
      'Encrypts duel telemetry logs with HMAC-SHA256 algorithms.':
          'Verschlüsselt Duell-Telemetrielogs mit HMAC-SHA256-Algorithmen.',
      'GET Dividend Vault': 'GET-Dividenden-Tresor',
      'Pays weekly dividends from conquered AR districts to all members.':
          'Zahlt wöchentliche Dividenden aus eroberten AR-Bezirken an alle Mitglieder aus.',
      'Escape from Abel Settlement': 'Flucht aus der Abel-Siedlung',
      'Sci-fi interval sprint. Escape from a pack of cybernetic wolves in a radioactive wasteland.':
          'Sci-Fi-Intervallsprint. Entkomme einem Rudel kybernetischer Wölfe in einem radioaktiven Ödland.',
      'Marsonaut 2026': 'Marsonaut 2026',
      'Rhythm run on Mars. Maintain a steady cadence to optimize exoskeleton oxygen reserves.':
          'Rhythmuslauf auf dem Mars. Halte eine konstante Schrittfrequenz, um die Sauerstoffreserven des Exoskeletts zu optimieren.',
      'Lactate Shadow': 'Laktatschatten',
      'Endurance pursuit race. Run at the fatigue threshold and shake off the ghost of your own personal record.':
          'Ausdauer-Verfolgungsrennen. Laufe an der Ermüdungsschwelle und schüttle den Geist deiner eigenen Bestleistung ab.',
      'Hard': 'Schwer',
      'Medium': 'Mittel',
      'Easy': 'Leicht',
      'Adventure completed! You earned +250 XP and +15 Morale!':
          'Abenteuer abgeschlossen! Du erhältst +250 EP und +15 Moral!',
      'CRISIS! CYBER-WOLVES ARE CLOSING IN! Keep cadence above {targetBpm} and sprint!':
          'KRISE! KYBER-WÖLFE NÄHERN SICH! Halte die Schrittfrequenz über {targetBpm} und sprinte!',
      'You were captured! Combo multiplier lost.':
          'Du wurdest erwischt! Combo-Multiplikator verloren.',
      'Escape successful! Bonus +1500 points!':
          'Flucht erfolgreich! Bonus +1500 Punkte!',
      'MISS!': 'VERFEHLT!',
      'PERFECT!': 'PERFEKT!',
      'GREAT!': 'GROSSARTIG!',
      'GOOD!': 'GUT!',
      'Score: {score}': 'Punktzahl: {score}',
      '{duration} min': '{duration} Min.',
      'Select Story': 'Geschichte wählen',
      'Story broadcast active': 'Geschichtsübertragung aktiv',
      'Player ready': 'Player bereit',
      'STOP RUN': 'LAUF STOPPEN',
      'START ADVENTURE': 'ABENTEUER STARTEN',
      'CYBER-WOLVES IN RANGE!': 'KYBER-WÖLFE IN REICHWEITE!',
      '{distance}m from you': '{distance}m von dir entfernt',
      'Your speed: {speed} m/s': 'Deine Geschwindigkeit: {speed} m/s',
      'SPRINT! Quick Tap': 'SPRINT! Schnelles Tippen',
      'CADENCE EXERGAMING TRACK': 'SCHRITTFREQUENZ-EXERGAMING-BAHN',
      'Start the adventure and tap to the rhythm of your strides!':
          'Starte das Abenteuer und tippe im Takt deiner Schritte!',
      'Park Stromovka (Prague)': 'Stromovka-Park (Prag)',
      'Quantum Cheetahs': 'Quanten-Geparden',
      'Medium (Zone 3)': 'Mittel (Zone 3)',
      'Letna Parks (Prague)': 'Letná-Gärten (Prag)',
      'Cybernetic Wolves': 'Kybernetische Wölfe',
      'Hard (Zone 4)': 'Schwer (Zone 4)',
      'Luzanky Park (Brno)': 'Lužánky-Park (Brünn)',
      'Solar Raptors': 'Solar Raptors',
      'Easy (Zone 2)': 'Leicht (Zone 2)',
      'My Academy': 'Meine Akademie',
      '🛑 Strain workout was interrupted. Sector was not conquered.':
          '🛑 Belastungstraining wurde unterbrochen. Sektor wurde nicht erobert.',
      '🏁 Workout completed! Sector weakened. You can now claim control!':
          '🏁 Training abgeschlossen! Sektor geschwächt. Du kannst jetzt die Kontrolle übernehmen!',
      'SECTOR CONQUERED!': 'SEKTOR EROBERT!',
      'Tactical assault in {name} completed successfully. The sector is now fully under your running academy control!':
          'Taktischer Angriff im Park {name} erfolgreich abgeschlossen. Der Sektor steht nun vollständig unter Kontrolle deiner Laufakademie!',
      'GAME PRESTIGE': 'SPIEL-PRESTIGE',
      'GET COINS': 'GET-MÜNZEN',
      'GEOLOCATION GUILD DISTRICT CONQUEST':
          'GEOLOKATIONS-GILDENBEZIRKSEROBERUNG',
      'Run in selected city parks to claim points for your guild. The guild with the highest weekly strain index claims control and receives dividends.':
          'Laufe in ausgewählten Stadtparks, um Punkte für deine Gilde zu sichern. Die Gilde mit dem höchsten wöchentlichen Belastungsindex übernimmt die Kontrolle und erhält Dividenden.',
      'CONTROLLED BY: {guild}': 'KONTROLLIERT VON: {guild}',
      'Sector A: Entry': 'Sektor A: Eingang',
      'Sector B: Center': 'Sektor B: Zentrum',
      'Sector C: Runout': 'Sektor C: Auslauf',
      'LIVE PHYSIOLOGICAL TELEMETRY': 'LIVE-PHYSIOLOGISCHE TELEMETRIE',
      'RUN SIMULATION': 'LAUFSIMULATION',
      'WORKOUT ENDED': 'TRAINING BEENDET',
      'Distance Covered': 'Zurückgelegte Distanz',
      'Workout Duration': 'Trainingsdauer',
      'Current Heart Rate': 'Aktuelle Herzfrequenz',
      'Mechanical Power': 'Mechanische Leistung',
      'BIOCHEM FUSION (FLOWBIO + LINGO SYNC)':
          'BIOCHEMISCHE FUSION (FLOWBIO + LINGO SYNC)',
      'Estimated sodium sweat loss: {sweat} ml • Glycogen consumed: {glycogen} g':
          'Geschätzter Natrium-Schweißverlust: {sweat} ml • Verbranntes Glykogen: {glycogen} g',
      'Sector control share:': 'Anteil an der Sektorkontrolle:',
      'DIVIDEND POOL': 'DIVIDENDEN-POOL',
      'RUNNERS IN SECTOR': 'LÄUFER IM SEKTOR',
      'ROUTE DIFFICULTY': 'ROUTENSCHWIERIGKEIT',
      'STOP RUN IN PARK': 'BELASTUNGSLAUF IM PARK STOPPEN',
      'START STRAIN RUN SIMULATOR': 'BELASTUNGSLAUF-SIMULATOR STARTEN',
      'CONSOLIDATE & CLAIM SECTOR': 'KONSOLIDIEREN & SEKTOR BEANSPRUCHEN',
      'SECTOR CONQUERED BY YOUR ACADEMY': 'SEKTOR VON DEINER AKADEMIE EROBERT',
      '⚠️ ALARM: Solar Raptors launched a massive strain attack on Letna Park!':
          '⚠️ ALARM: Solar Raptors haben einen massiven Belastungsangriff auf den Letná-Park gestartet!',
      '⚡ ANOMALY: Double GET reward detected in Stromovka Park for 2 hours!':
          '⚡ ANOMALIE: Doppelte GET-Belohnung im Stromovka-Park für 2 Stunden erkannt!',
      '🛡️ DEFENSE: Quantum Shield of Quantum Cheetahs in Luzanky stabilized at 100%.':
          '🛡️ VERTEIDIGUNG: Quantenschild der Quanten-Geparden in Lužánky auf 100 % stabilisiert.',
      '🤖 TELEMETRY: NeonStrider contributed 24.8 km to operation Mitochondrial Overload.':
          '🤖 TELEMETRIE: NeonStrider hat 24,8 km zur Operation Mitochondriale Überlastung beigetragen.',
      '☠️ SYSTEM: Lactate breakdown detected in sector C of Letna battlefield.':
          '☠️ SYSTEM: Laktatabbau im Sektor C des Letná-Schlachtfelds festgestellt.',
      'STRAIN INJECTED! Your biometric data has been credited to the syndicate reactor.':
          '🚀 BELASTUNG EINGESPEIST! Ihre biometrischen Daten wurden dem Syndikatsreaktor gutgeschrieben.',
      'Insufficient strain Stamina for airdrop! Run more in the field.':
          '⚠️ Unzureichende Ausdauer für den Airdrop! Trainiere mehr im Gelände.',
      'Insufficient GET tokens to deploy this equipment!':
          '⚠️ Nicht genügend GET-Tokens zum Bereitstellen dieser Ausrüstung!',
      'EQUIPMENT DEPLOYED: {item} guards sector {park}.':
          '📡 AUSRÜSTUNG EINGESETZT: {item} sichert Sektor {park}.',
      '+10% Speed Point yield (Speed)': '+10% Speed-Punkte-Ertrag (Tempo)',
      '+12% climb points (Elevation)': '+12% Höhenmeter-Punkte (Steigung)',
      '+15% HRV recovery rate (Recovery)':
          '+15% HRV-Erholungsrate (Regeneration)',
      'RUNNER FACTION ALLIANCE': 'LÄUFER-FRAKTIONSALLIANZ',
      'CYBER-WOLVES': 'KYBER-WÖLFE',
      'QUANTUM CHEETAHS': 'QUANTEN-GEPARDEN',
      'SOLAR RAPTORS': 'SOLAR RAPTORS',
      'ACTIVE GUILD SYNDICATE': 'AKTIVES GILDE-SYNDIKAT',
      'GUILD INFLUENCE TACTICAL MAP': 'TAKTIK-KARTE DES GILDE-EINFLUSSES',
      'Urban parks and geolocation nodes':
          'Stadtparks und Geolokalisierungsknoten',
      'MY CONTROL: 48%': 'MEINE KONTROLLE: 48%',
      'Cyber-Wolves (Prague)': 'Kyber-Wölfe (Prag)',
      'Solar Raptors (Brno)': 'Solar Raptors (Brünn)',
      'BIOMETRIC STRAIN TACTICAL INJECTION':
          'TAKTIK-INJEKTION BIOMETRISCHER BELASTUNG',
      'Convert Stamina to guild influence points':
          'Wandle Ausdauer in Gilde-Einflusspunkte um',
      'READY FOR DATA AIRDROP': 'BEREIT FÜR DATEN-AIRDROP',
      'UPLOADING BIOMETRICS...': 'BIOMETRIE WIRD HOCHGELADEN...',
      'EXECUTE TACTICAL AIRDROP (45 STAMINA)':
          'TAKTIK-AIRDROP AUSFÜHREN (45 AUSDAUER)',
      'CO-OP: SYNDICATE OPERATIONS': 'KOOP: SYNDIKATS-OPERATIONEN',
      'ACTIVE CHALLENGES': 'AKTIVE HERAUSFORDERUNGEN',
      'Operation "Mitochondrial Overload"':
          'Operation "Mitochondriale Überlastung"',
      'Run collective distance to charge clan antenna.':
          'Gemeinsam Distanz laufen, um die Clan-Antenne aufzuladen.',
      'Operation "Lactate Shield"': 'Operation "Laktat-Schild"',
      'Collective time in Zone 4+ to form defensive field.':
          'Gemeinsame Zeit in Zone 4+, um ein Schutzfeld aufzubauen.',
      'Operation "Quantum Link"': 'Operation "Quanten-Verbindung"',
      'Total step count to synchronize clan aura.':
          'Gesamte Schrittzahl zur Synchronisierung der Clan-Aura.',
      'STEPS': 'SCHRITTE',
      'DEPLOYABLE ARSENAL & DEFENSE': 'EINSATZBEREITES ARSENAL & VERTEIDIGUNG',
      'Secure control over park {park} by deploying guild structures with GET tokens.':
          'Sichere die Kontrolle über den Park {park} durch den Einsatz von Gildenstrukturen mit GET-Tokens.',
      'Tachyon Beacon (1.5x Multiplier)': 'Tachyonen-Bake (1.5x-Multiplikator)',
      'Quantum Shield Generator': 'Quantenschild-Generator',
      'Neuro-Modulation Jammer': 'Neuromodulations-Störsender',
      'Tachyon Beacon': 'Tachyonen-Bake',
      'Multiplies syndicate points by 1.5x in park {park} for 24 hours.':
          'Multipliziert Syndikatspunkte mit 1,5x im Park {park} für 24 Stunden.',
      'Stabilizes influence in park and blocks control decay for 12 hours.':
          'Stabilisiert den Einfluss im Park und stoppt den Kontrollverlust für 12 Stunden.',
      'Jams enemy sensors and masks our telemetry in sector.':
          'Stört gegnerische Sensoren und maskiert unsere Telemetrie im Sektor.',
      'Talent tree saved · rating {rating}%':
          'Talentbaum gespeichert · Bewertung {rating}%',
      'Unlock first: {blocked}': 'Zuerst freischalten: {blocked}',
      'RANK {rank} · +{gain} {stat}': 'RANG {rank} · +{gain} {stat}',
      'Convergence C{tier}: {title}': 'Konvergenz K{tier}: {title}',
      'Need {points} more for the full path.':
          'Für den gesamten Pfad fehlen {points}.',
      'Unlocked {nodes} for {points}.': '{nodes} für {points} freigeschaltet.',
      'Slots are full — remove something first.':
          'Slots sind voll — entferne zuerst etwas.',
      'This rank cannot be refunded now.':
          'Dieser Rang kann jetzt nicht zurückerstattet werden.',
      'Refunded {points} for {coins}.': '{points} für {coins} zurückerstattet.',
      'Build "{name}" loaded.': 'Build „{name}“ geladen.',
      'No free points — win a race and come back.':
          'Keine freien Punkte — gewinne ein Rennen und komm zurück.',
      'Nothing left to unlock in this branch.':
          'In diesem Zweig gibt es nichts mehr freizuschalten.',
      'Not enough coins': 'Nicht genug Münzen',
      'Resetting talents costs {cost}. You only have {coins}.':
          'Talente zurücksetzen kostet {cost}. Du hast nur {coins}.',
      'Reset talents?': 'Talente zurücksetzen?',
      'Refunds all invested points and restores attributes to base level. Costs {cost}.':
          'Erstattet alle investierten Punkte zurück und setzt Attribute auf das Basisniveau. Kostet {cost}.',
      'CONFIRM': 'BESTÄTIGEN',
      'Talents reset · refunded {points}':
          'Talente zurückgesetzt · {points} erstattet',
      'Academy Lvl {level} • {tier}': 'Akademie Lvl {level} • {tier}',
      'Back to constellation': 'Zurück zur Konstellation',
      'BIOMETRICS · {overall}': 'BIOMETRIE · {overall}',
      'Select an ultimate talent in the tree and insert it into a slot.':
          'Wähle ein ultimatives Talent im Baum und platziere es im Slot.',
      '{title} · active ({gains})': '{title} · aktiv ({gains})',
      '{title} · needs {pct}% of branch ({gains})':
          '{title} · benötigt {pct}% des Zweigs ({gains})',
      '{title} · each branch must have {pct}% ({gains})':
          '{title} · jeder Zweig benötigt {pct}% ({gains})',
      'Unsaved Changes': 'Ungespeicherte Änderungen',
      'Invested points will be lost if you leave now.':
          'Investierte Punkte gehen verloren, wenn du jetzt verlässt.',
      'LEAVE WITHOUT SAVING': 'OHNE SPEICHERN VERLASSEN',
      'Name Build': 'Build benennen',
      'Sprinter, Distance runner…': 'Sprinter, Ausdauerläufer…',
      'SAVE': 'SPEICHERN',
      '{n} point|{n} points|{n} points': '{n} Punkt|{n} Punkte|{n} Punkte',
      '{n} coin|{n} coins|{n} coins': '{n} Münze|{n} Münzen|{n} Münzen',
      '{n} node|{n} nodes|{n} nodes': '{n} Knoten|{n} Knoten|{n} Knoten',
      'Curved carbon plate with tungsten carbide micro-spikes for maximum kinetic energy return.':
          'Geschwungene Carbonplatte mit Wolframcarbid-Mikrodornen für maximale kinetische Energierückgabe.',
      'Hydrophobic nano-fiber with sharkskin texture for radical turbulence reduction in sprints above 10 m/s.':
          'Hydrophobe Nanofaser mit Haifischhaut-Textur für radikale Turbulenzreduktion bei Sprints über 10 m/s.',
      'High-speed PPG and ECG sensor at 200 Hz for instant parasympathetic recovery detection.':
          'Hochgeschwindigkeits-PPG- und EKG-Sensor mit 200 Hz zur sofortigen Erkennung der parasympathischen Erholung.',
      'Experimental fiberglass with graphene core engineered for extreme angular loads during takeoff.':
          'Experimentelles Fiberglas mit Graphenkern für extreme Winkelbelastungen beim Absprung.',
      'Pneumatic compression chamber at -15 °C to accelerate blood lactate clearance by 55%.':
          'Pneumatische Kompressionskammer bei -15 °C zur Beschleunigung des Blutlaktatabbaus um 55 %.',
      'Mobile mask with regulated oxygen fraction to accelerate ATP resynthesis after intense intervals.':
          'Mobile Maske mit reguliertem Sauerstoffanteil zur Beschleunigung der ATP-Resynthese nach harten Intervallen.',
      'Geometrically optimized Grade 5 titanium needles reducing shear friction in turns.':
          'Geometrisch optimierte Nadeln aus Titan Grad 5 zur Reduzierung der Scherreibung in Kurven.',
      'Heads-up display projecting split times and heart rate directly into runner field of view.':
          'Head-Up-Display, das Zwischenzeiten und Herzfrequenz direkt in das Sichtfeld des Läufers projiziert.',
      'No achievements found': 'Keine Erfolge gefunden',
      'Race and complete training sessions to unlock honors and awards.':
          'Nimm an Rennen teil und absolviere Trainingseinheiten, um Ehrungen freizuschalten.',
      'First Victory': 'Erster Sieg',
      'Win your first career race.': 'Gewinne dein erstes Karriererennen.',
      'In Form': 'In Topform',
      'Win 5 races in total.': 'Gewinne insgesamt 5 Rennen.',
      'Local Hero': 'Lokaler Held',
      'Gain 100 fans in the community.': 'Gewinne 100 Fans in der Community.',
      'Rising Star': 'Aufsteigender Stern',
      'Reach 1,000 fans.': 'Erreiche 1.000 Fans.',
      'Getting Serious': 'Es wird ernst',
      'Reach prestige level 5.': 'Erreiche Prestige-Stufe 5.',
      'Personal Best': 'Persönliche Bestleistung',
      'Set a new personal best (PB).':
          'Stelle eine neue persönliche Bestleistung (PB) auf.',
      'Athlete Stats': 'Athleten-Statistiken',
      'App Synchronization': 'App-Synchronisation',
      'CYBER-RUNNER': 'CYBER-LÄUFER',
      'CRYSTALS': 'KRISTALLE',
      'DAILY STREAK: {days} DAYS': 'TÄGLICHE SERIE: {days} TAGE',
      'Bonus: +{bonus}% Bio-XP multiplier':
          'Bonus: +{bonus}% Bio-XP-Multiplikator',
      'CYCLE SHIELD': 'ZYKLUS-SCHUTZ',
      'Inventory: {count} pcs': 'Inventar: {count} Stk.',
      'CYBERNETIC BIOMETRIC AVATAR': 'KYBERNETISCHER BIOMETRISCHER AVATAR',
      '3D visualization of runner energy aura':
          '3D-Visualisierung der Läufer-Energieaura',
      'BOOST: {seconds}s': 'BOOST: {seconds}s',
      'RESET CAMERA': 'KAMERA ZURÜCKSETZEN',
      'DRAG TO ROTATE 3D ORBIT': 'ZIEHEN, UM 3D-ORBIT ZU DREHEN',
      'ACTIVE EFFECT: MITOCHONDRIAL REGENERATION':
          'AKTIVER EFFEKT: MITOCHONDRIALE REGENERATION',
      'Aura exhibits standard baseline homeostasis. Brew a potion to charge shield.':
          'Die Aura zeigt normale Basis-Homöostase. Braue einen Trank, um den Schild aufzuladen.',
      'DAILY BIOMETRIC RESEARCH QUESTS':
          'TÄGLICHE BIOMETRISCHE FORSCHUNGSAUFGABEN',
      'TODAY': 'HEUTE',
      'Mitochondrial Zone Training': 'Mitochondriales Zonentraining',
      'Run 15 minutes in aerobic Zone 2 to stimulate mitochondrial density.':
          'Laufe 15 Minuten in der aeroben Zone 2, um die Mitochondriendichte zu stimulieren.',
      'CNS Coherence Resonator': 'ZNS-Kohärenzresonator',
      'Achieve 85% cardiorespiratory stability in a 1-minute breath trainer.':
          'Erreiche 85% kardiorespiratorische Stabilität in einem 1-minütigen Atemtrainer.',
      'Regeneration Potion Synthesis': 'Regenerationstrank-Synthese',
      'Brew an anti-inflammatory muscle recovery gel in the alchemical cauldron.':
          'Braue im Alchemiekessel ein entzündungshemmendes Muskelregenerationsgel.',
      'CLAIM': 'EINFORDERN',
      'DONE': 'FERTIG',
      'SIMULATE EXERCISE': 'ÜBUNG SIMULIEREN',
      'MITOCHONDRIAL CAULDRON (POTION BREW)':
          'MITOCHONDRIALER KESSEL (TRANK BRAUEN)',
      'ALCHEMY': 'ALCHEMIE',
      'Brew potions by consuming herbs gathered from your active routes to trigger temporary recovery boosts.':
          'Braue Tränke aus Kräutern deiner aktiven Routen, um temporäre Regenerations-Boosts zu aktivieren.',
      'Herb 1 (Base):': 'Kraut 1 (Basis):',
      'Herb 2 (Catalyst):': 'Kraut 2 (Katalysator):',
      'Ginger (Stamina)': 'Ingwer (Ausdauer)',
      'Blueberries (Antiox)': 'Blaubeeren (Antiox)',
      'Turmeric (Shield)': 'Kurkuma (Schild)',
      'BREWING: {progress}%': 'BRAUEN: {progress}%',
      'BREW POTION (REGEN BOOST)': 'TRANK BRAUEN (REGEN-BOOST)',
      'ACTIVE RAID': 'AKTIVER RAID',
      'Defeat the Weekly Boss together with your entire guild by contributing running kilometers and unlocked biometric crystals.':
          'Besiege den wöchentlichen Boss zusammen mit deiner Gilde durch Laufkilometer und biometrische Kristalle.',
      'Raid ends in: 2d 14h 22m': 'Raid endet in: 2T 14Std 22Min',
      'RELEASE ENERGY (-5 crystals)': 'ENERGIE FREISETZEN (-5 Kristalle)',
      'TOP GUILD CONTRIBUTORS (KILOMETERS & RESONANCE):':
          'TOP-GILDENBEITRAGENDE (KILOMETER & RESONANZ):',
      'You (NeonStrider)': 'Du (NeonStrider)',
      '✨ Quest "{title}" completed! You earned +{xp} Bio-XP and +{crystals} Cyber-Crystals!':
          '✨ Quest "{title}" abgeschlossen! Du hast +{xp} Bio-XP und +{crystals} Cyber-Kristalle erhalten!',
      '👑 LEVEL UP! Your Academy Level increased! Unlocked new talents.':
          '👑 LEVEL UP! Dein Akademie-Level ist gestiegen! Neue Talente freigeschaltet.',
      '🛡️ Streak Shield ACTIVATED! Your {days}-day streak is protected for 24 hours.':
          '🛡️ Serien-Schild AKTIVIERT! Deine {days}-tägige Serie ist für 24 Stunden geschützt.',
      '🧪 Potion Brewed: {name}! (+15% Stamina Recovery active)':
          '🧪 Trank gebraut: {name}! (+15% Ausdauer-Erholung aktiv)',
      '❌ Insufficient Cyber-Crystals to release clan energy.':
          '❌ Nicht genügend Cyber-Kristalle zum Freisetzen der Clan-Energie.',
      'Clan Endurance Potion ({ing1} + {ing2})':
          'Clan-Ausdauertrank ({ing1} + {ing2})',
      'Campus Stadium': 'Campus-Stadion',
      'Upgrade Laboratory': 'Upgrade-Labor',
      'Records Museum': 'Rekordemuseum',
      'Recover Clinic': 'Erholungsklinik',
      'Diet Kitchen': 'Ernährungsküche',
      'Wind Tunnel': 'Windkanal',
      'Altitude Vault': 'Höhenkammer-Tresor',
      'Focus Temple': 'Fokus-Tempel',
      'Guild Hall': 'Gildenhalle',
      'Open Boutique': 'Boutique öffnen',
      'Hall of Records': 'Ruhmeshalle der Rekorde',
      'Cadence Tunnel': 'Trittfrequenz-Tunnel',
      'Cyber Nexus': 'Cyber-Nexus',
      'Guild Fortress': 'Gildenfestung',
      'Event: {event}': 'Disziplin: {event}',
      'Strategy: {strat}': 'Strategie: {strat}',
      'Atmosphere: {atm}': 'Atmosphäre: {atm}',
      'Form: {form}%': 'Form: {form}%',
      'Wins: {n}': 'Siege: {n}',
      'Podiums: {n}': 'Podestplätze: {n}',
      'Launch the race simulator directly from the safe hub.':
          'Starte den Rennsimulator direkt vom sicheren Campus aus.',
      'Review recovery, mechanics and progression in a stable text-first mode.':
          'Überprüfe Erholung, Mechanik und Fortschritt in einem stabilen Modus.',
      'Browse style, identity and gear concepts without the heavy renderer.':
          'Durchstöbere Stil, Identität und Premium-Ausrüstung ohne schweren Renderer.',
      'Read legacy, achievements and season progress in safe mode.':
          'Lies Ruhmeshalle, Erfolge und Saisonfortschritt im sicheren Modus.',
      'Relax and release muscle tension with the breath-sync mini-game.':
          'Entspanne Muskelspannung und regeneriere im Atem-Synchronisations-Minispiel.',
      'Customize fueling plans and analyze glycemic curve trends.':
          'Passe Ernährungspläne an und analysiere glykämische Kurventrends.',
      'Run cadence-assist intervals in the visual rhythm simulator.':
          'Laufe Trittfrequenz-Intervalle im visuellen Rhythmus-Simulator.',
      'Train VO2 max aerobic base and trigger hematocrit stimulus.':
          'Trainiere die aerobe VO2-Max-Basis und setze den Hämatokrit-Reiz.',
      'Calibrate deep focus with custom binaural ambient soundscapes.':
          'Kalibriere tiefen Fokus und Meditation im Cyber-Nexus.',
      'Coordinate club wars, co-op raids, and share Kudos with friends.':
          'Koordiniere Clubkriege, Koop-Raids und teile Kudos mit Freunden.',
      'Meets': 'Meetings',
      'Simulate Meet': 'Meeting simulieren',
      'Prize Purse': 'Preisgeld',
      'Diamond Trophy': 'Diamant-Trophäe',
      'Points Table': 'Punktetabelle',
      'Next Meet': 'Nächstes Meeting',
      'Simulate Race': 'Rennen simulieren',
      'Diamond League Champion': 'Diamond League Champion',
      'Congratulations! You won the Diamond Trophy.':
          'Glückwunsch! Du hast die Diamant-Trophäe gewonnen.',
      'Finish: {place} ({pts} pts, {prize})':
          'Ziel: {place} ({pts} Pkt., {prize})',
      'Qualified': 'Qualifiziert',
      'Not Qualified': 'Nicht qualifiziert',
      'Hra': 'Spiel',
      'Active': 'Aktiv',
      'Manage': 'Verwalten',
      'Activate': 'Aktivieren',
      'Restore': 'Wiederherstellen',
      'Free Tier': 'Kostenlose Stufe',
      'About': 'Über die App',
      'Personal Bests': 'Persönliche Bestleistungen',
      'Equipment & Shoes': 'Ausrüstung & Schuhe',
      'Settings & Integrations': 'Einstellungen & Integrationen',
      'Recovery & Rest Center': 'Erholungs- & Ruhezentrum',
      'Training Planner & Blocks': 'Trainingsplaner & Blöcke',
      'Scientific Lab & Diagnostics': 'Wissenschaftliches Labor & Diagnostik',
      'Command Deck (50+ modules & OS)': 'Command Deck (50+ Module & OS)',
      'Sensors & Data Telemetry': 'Sensoren & Datentelemetrie',
      'Connected Services (Strava, Garmin)':
          'Verbundene Dienste (Strava, Garmin)',
      'Preferences & App Settings': 'Präferenzen & App-Einstellungen',
      'Fitness & Recovery': 'Fitness & Erholung',
      'Readiness': 'Bereitschaft',
      'Optimal': 'Optimal',
      'Workouts': 'Workouts',
      'Recorded': 'Aufgezeichnet',
      'Active Shoes': 'Aktive Schuhe',
      'Tracked': 'Verfolgt',
      'Resting HR': 'Ruheherzfrequenz',
      'Baseline': 'Basiswert',
      'LANGUAGE & REGION': 'SPRACHE & REGION',
      'SUBSCRIPTION & VIP MEMBERSHIP': 'ABONNEMENT & VIP-MITGLIEDSCHAFT',
      'APPLICATION & NETWORK MODE': 'APP- & NETZWERKMODUS',
      'GRAPHICS & HAPTICS (PERFORMANCE)': 'GRAFIK & HAPTIK (LEISTUNG)',
      'AI COACH (COACH ENGINE)': 'KI-COACH (COACH ENGINE)',
      'CONNECTED FITNESS SERVICES': 'VERBUNDENE FITNESSDIENSTE',
      'CLOUD BACKUP & ACCOUNT': 'CLOUD-BACKUP & KONTO',
      'GUIDE & COMPLIANCE': 'LEITFADEN & COMPLIANCE',
      'Language change applies immediately across the app and training plan.':
          'Die Sprachänderung gilt sofort für die gesamte App und den Trainingsplan.',
      'You can change or cancel your subscription anytime in your Apple ID settings.':
          'Du kannst dein Abo jederzeit in den Apple-ID-Einstellungen ändern oder kündigen.',
      'You can change or cancel your subscription anytime in your Google Play account settings.':
          'Du kannst dein Abo jederzeit in den Google-Play-Kontoeinstellungen ändern oder kündigen.',
      'You can change or cancel your subscription anytime in your Apple ID / Google account settings.':
          'Du kannst dein Abo jederzeit in deinen Apple-ID- / Google-Kontoeinstellungen ändern oder kündigen.',
      'Subscription unlocks full biomechanics, 3D stadium, and unlimited AI coach.':
          'Das Abonnement schaltet volle Biomechanik, 3D-Stadion und unbegrenzten KI-Coach frei.',
      'Full Offline Mode': 'Vollständiger Offline-Modus',
      'Cloud & Online Mode': 'Cloud- & Online-Modus',
      'Development Online Mode': 'Entwicklungs-Online-Modus',
      'Stand-alone mobile operation without cloud':
          'Eigenständiger mobiler Betrieb ohne Cloud',
      'Online cloud sync enabled': 'Online-Cloud-Synchronisierung aktiviert',
      'Connected to PC server (localhost)':
          'Mit PC-Server verbunden (localhost)',
      'Everything runs 100% locally on device. 26 disciplines, biometrics, AI coach, and 3D stadium work without internet.':
          'Alles läuft zu 100 % lokal auf dem Gerät. 26 Disziplinen, Biometrie, KI-Coach und 3D-Stadion funktionieren ohne Internet.',
      'Synchronizes your workouts, recovery, and backups securely with cloud services.':
          'Synchronisiert Workouts, Erholung und Backups sicher mit Cloud-Diensten.',
      'App connects to local development server on PC.':
          'Die App verbindet sich mit dem lokalen Entwicklungsserver auf dem PC.',
      'Graphics profile and haptics adapt to battery state and CPU temperature.':
          'Grafikprofil und Haptik passen sich an Batteriestand und CPU-Temperatur an.',
      '3D Stadium graphics profile': '3D-Stadion-Grafikprofil',
      'Phone haptic feedback': 'Haptisches Feedback des Telefons',
      'Tactile feedback on start, foot strike, and breaking records':
          'Taktiles Feedback bei Start, Bodenkontakt und neuen Rekorden',
      'Test haptics': 'Haptik testen',
      '3D spatial background effects': 'Räumliche 3D-Hintergrundeffekte',
      'Enable stadium spatial mesh and particle effects':
          'Räumliches Stadion-Netz und Partikeleffekte aktivieren',
      'Olympic Stadium Guide': 'Olympiastadion-Leitfaden',
      'World Athletics rules, running cadence, and technique':
          'World-Athletics-Regeln, Schrittfrequenz und Lauftechnik',
      'Health protection policy & WADA ISPP compliance':
          'Gesundheitsschutz-Richtlinie & WADA-ISPP-Konformität',
      '100% local storage, zero tracking, and biometric protection':
          '100 % lokale Speicherung, kein Tracking und biometrischer Schutz',
      '100 lifestyle, biomechanics, and terrain variables power AI recommendations.':
          '100 Lebensstil-, Biomechanik- und Geländevariablen steuern die KI-Empfehlungen.',
      'Lifestyle, recovery, and terrain configuration':
          'Konfiguration von Lebensstil, Erholung und Gelände',
      'Configure': 'Konfigurieren',
      'Data is encrypted and securely backed up in the cloud.':
          'Daten werden verschlüsselt und sicher in der Cloud gesichert.',
      'Sign in to sync and restore data after reinstalling.':
          'Melde dich an, um Daten zu synchronisieren und nach Neuinstallation wiederherzustellen.',
      'Cloud backup active': 'Cloud-Backup aktiv',
      'Sign in to sync data': 'Zum Synchronisieren anmelden',
      'Download workouts and stats from cloud':
          'Workouts und Statistiken aus der Cloud herunterladen',
      'Workouts from Garmin watches and Strava automatically sync to your athletic profile.':
          'Workouts von Garmin-Uhren und Strava werden automatisch mit deinem Athletenprofil synchronisiert.',
      'Automatic run sync': 'Automatische Lauf-Synchronisierung',
      'Activities, heart rate, and sleep':
          'Aktivitäten, Herzfrequenz und Schlaf',
      'App version': 'App-Version',
      'Privacy & Data (GDPR)': 'Datenschutz & Daten (DSGVO)',
      'Connect Strava': 'Strava verbinden',
      'Choose a connection method to sync your training activities.':
          'Wähle eine Verbindungsmethode zur Synchronisierung deiner Trainingsaktivitäten.',
      'Official Strava browser authorization':
          'Offizielle Strava-Autorisierung im Browser',
      'Test connection (Sandbox)': 'Testverbindung (Sandbox)',
      'Connection simulation failed.': 'Verbindungssimulation fehlgeschlagen.',
      'Garmin Connect Authorization': 'Garmin-Connect-Autorisierung',
      '1. Click "Authorize" in the opened Garmin window.':
          '1. Klicke im geöffneten Garmin-Fenster auf "Authorize".',
      '2. Wait for redirect back to the app.':
          '2. Warte auf die Weiterleitung zurück zur App.',
      '3. Connection will complete automatically.':
          '3. Die Verbindung wird automatisch abgeschlossen.',
      'Simulate connection (Sandbox)': 'Verbindung simulieren (Sandbox)',
      'Disconnect Garmin Connect?': 'Garmin Connect trennen?',
      'This will stop automatic activity and wellness data sync from Garmin. Your existing data will remain.':
          'Dadurch wird die automatische Synchronisierung von Aktivitäten und Wellness-Daten von Garmin gestoppt. Bestehende Daten bleiben erhalten.',
      'Disconnect Garmin': 'Garmin trennen',
      'Failed to connect to Garmin Connect.':
          'Verbindung mit Garmin Connect fehlgeschlagen.',
      'Purchases restored successfully!':
          'Käufe erfolgreich wiederhergestellt!',
      'No previous purchases found.': 'Keine früheren Käufe gefunden.',
      'Manage subscription in store': 'Abonnement im Store verwalten',
      'Restore previous purchases': 'Frühere Käufe wiederherstellen',
      'Unlock full potential with premium membership':
          'Schalte das volle Potenzial mit der Premium-Mitgliedschaft frei',
      'No ads and double XP boost': 'Keine Werbung und doppelter XP-Boost',
      'Advanced metrics, satellite maps, and 100% ad-free':
          'Erweiterte Metriken, Satellitenkarten und 100 % werbefrei',
      'Bioenergetics, lactate curves, and 100% ad-free':
          'Bioenergetik, Laktatkurven und 100 % werbefrei',
      'Telemetry & Data Unlock': 'Telemetrie & Datenfreischaltung',
      'History is loading...': 'Verlauf wird geladen...',
      'Equipment stats are loading...':
          'Ausrüstungsstatistiken werden geladen...',
      'pairs': 'Paare',
      'Today Brief': 'Heutige Empfehlung',
      'CONFIDENCE: ': 'VERTRAUEN: ',
      'FRESHNESS: ': 'AKTUALITÄT: ',
      'LIVE': 'LIVE',
      'Not closed yet': 'Noch nicht abgeschlossen',
      'session done': 'Training absolviert',
      'sessions done': 'Trainings absolviert',
      'Failed to establish database connection with Runcyra backend.':
          'Verbindung zum Runcyra-Backend-Server konnte nicht hergestellt werden.',
      'No active training priorities': 'Keine aktiven Trainingsprioritäten',
      'Priorities will appear here once the coach schedules activities.':
          'Prioritäten erscheinen hier, sobald der Coach Aktivitäten plant.',
      'WHAT NOW?': 'WAS JETZT?',
      'Fuel': 'Ernährung',
      'Recovery': 'Erholung',
      'Runner': 'Läufer',
      'Durable engine': 'Ausdauermotor',
      'Build consistency': 'Beständigkeit aufbauen',
      'FREE TIER': 'KOSTENLOSE STUFE',
      'Biometrics & workout sync': 'Biometrie & Workout-Synchronisierung',
      'Steps, Sleep, HRV & Workouts': 'Schritte, Schlaf, HRV & Workouts',
      'Workouts from Apple Health, Garmin, and Strava automatically sync to your athletic profile.':
          'Workouts aus Apple Health, Garmin und Strava werden automatisch in dein Athletenprofil synchronisiert.',
      'Write workouts to Apple Health': 'Workouts in Apple Health schreiben',
      'Write workouts to Health Connect':
          'Workouts in Health Connect schreiben',
      'Automatically save finished GPS runs to Health':
          'Abgeschlossene GPS-Läufe automatisch in Health speichern',
      'Share Performance Card': 'Leistungskarte teilen',
      'Send to Watch': 'An Watch senden',
      'Plan tomorrow': 'Morgen planen',
      'Close fuel gap': 'Energielücke schließen',
      'Back this session with recovery fuel and hydration.':
          'Unterstütze diese Einheit mit Regenerationsernährung und Hydration.',
      'Keep the next session supported with cleaner fuel timing.':
          'Unterstütze die nächste Einheit mit sauberem Ernährungs-Timing.',
      'Protect recovery': 'Erholung schützen',
      'Tune the notes': 'Notizen ergänzen',
      'Longer load means tomorrow should stay supportive.':
          'Höhere Belastung bedeutet, dass es morgen regenerativ bleiben sollte.',
      'Capture the session context while it is still fresh.':
          'Halte den Trainingskontext fest, solange er noch frisch ist.',
      'Check whether discipline, protein or recovery is the next repeatable edge.':
          'Prüfe, ob Disziplin, Protein oder Erholung dein nächster konstanter Vorteil ist.',
      'Reachable & synced': 'Erreichbar & synchronisiert',
      'Paired, app installed': 'Gekoppelt, App installiert',
      'Paired, install Watch app': 'Gekoppelt — Watch-App installieren',
      'Not paired': 'Nicht gekoppelt',
      'Sync': 'Synchronisieren',
      'Watch workout saved': 'Apple-Watch-Workout gespeichert',
      'Apple Watch synced': 'Apple Watch synchronisiert',
      'APPLE METRICKIT DIAGNOSTICS': 'APPLE METRICKIT-DIAGNOSE',
      'Clear Outbox': 'Ausgang leeren',
      'MetricKit outbox cleared': 'MetricKit-Ausgang geleert',
      'Cloud endpoint not configured': 'Cloud-Endpunkt nicht konfiguriert',
      'Local development backend active': 'Lokaler Entwicklungsserver aktiv',
      'MONDAY': 'MONTAG',
      'TUESDAY': 'DIENSTAG',
      'WEDNESDAY': 'MITTWOCH',
      'THURSDAY': 'DONNERSTAG',
      'FRIDAY': 'FREITAG',
      'SATURDAY': 'SAMSTAG',
      'SUNDAY': 'SONNTAG',
      'JANUARY': 'JANUAR',
      'FEBRUARY': 'FEBRUAR',
      'MARCH': 'MÄRZ',
      'APRIL': 'APRIL',
      'MAY': 'MAI',
      'JUNE': 'JUNI',
      'JULY': 'JULI',
      'AUGUST': 'AUGUST',
      'SEPTEMBER': 'SEPTEMBER',
      'OCTOBER': 'OKTOBER',
      'NOVEMBER': 'NOVEMBER',
      'DECEMBER': 'DEZEMBER',
      'Mon': 'Mo',
      'Tue': 'Di',
      'Wed': 'Mi',
      'Thu': 'Do',
      'Fri': 'Fr',
      'Sat': 'Sa',
      'Sun': 'So',
      'Monday': 'Montag',
      'Tuesday': 'Dienstag',
      'Wednesday': 'Mittwoch',
      'Thursday': 'Donnerstag',
      'Friday': 'Freitag',
      'Saturday': 'Samstag',
      'Sunday': 'Sonntag',
      'Good morning': 'Guten Morgen',
      'Good afternoon': 'Guten Tag',
      'Good evening': 'Guten Abend',
      'Predictor': 'Prognose',
      'Shoes': 'Schuhe',
      'Smartwatch': 'Uhr',
      'DAILY STRAIN & RECOVERY': 'TÄGLICHE BELASTUNG & ERHOLUNG',
      'WAITING FOR SENSOR DATA': 'WARTE AUF SENSORDATEN',
      'Connect Apple Health or a smartwatch for real recovery and strain scores.':
          'Verbinde Apple Health oder eine Smartwatch für echte Erholungs- und Belastungswerte.',
      'READY TO PERFORM': 'BEREIT FÜR BELASTUNG',
      'MAINTENANCE MODE': 'ERHALTUNGSMODUS',
      'RECOVERY NEEDED': 'ERHOLUNG ERFORDERLICH',
      'Target strain: {min} - {max}': 'Zielbelastung: {min} – {max}',
      'baseline {value}': 'Norm {value}',
      'Sleep': 'Schlaf',
      'debt +{min}m': 'Defizit +{min}m',
      'recovered': 'erholt',
      'Recovery jog Z1 (Smart Coach)': 'Regenerationslauf Z1 (Smart Coach)',
      'Adapted from morning biometrics and muscle fatigue to restore parasympathetic recovery and clear lactate.':
          'Basierend auf morgendlicher Biometrie und Muskelermüdung zur Erholung angepasst.',
      'Today adapted for recovery': 'Heute auf Erholung angepasst',
      'Plan adjusted to an easy Z1 recovery jog.':
          'Plan auf einen lockeren Z1-Erholungslauf angepasst.',
      'Electrolyte hydration and light recovery nutrition.':
          'Elektrolyt-Hydration und leichte Regenerationskost.',
      "Today's workout saved as an easy recovery jog. Fuel: {hint}":
          'Heutiges Training als lockerer Erholungslauf gespeichert. Energie: {hint}',
      "Today's workout saved as an easy recovery jog.":
          'Heutiges Training als lockerer Erholungslauf gespeichert.',
      'Morning coach adaptation: Low recovery / fatigue detected':
          'Morgen-Coach-Anpassung: Niedrige Erholung / Ermüdung erkannt',
      'Recovery shield activated! Your streak is protected today.':
          'Erholungsschild aktiviert! Deine Serie ist heute geschützt.',
      'Shield was already activated today or has been used.':
          'Schild wurde heute bereits aktiviert oder ist aufgebraucht.',
      'Pre-run setup': 'Vorbereitung vor dem Lauf',
      'Choose footwear, pace, and options': 'Schuhwahl, Tempo und Optionen',
      'GPS ready': 'GPS bereit',
      'DEFAULT RUNNING SHOES': 'STANDARD-LAUFSCHUHE',
      'Change shoes': 'Schuhe wechseln',
      'Standard training shoes': 'Standard-Trainingsschuhe',
      'Logged {dist} km / max {max} km': '{dist} km erfasst / max. {max} km',
      'Ready to record': 'Bereit zur Aufzeichnung',
      'WORKOUT TYPE': 'TRAININGSTYP',
      'Free run': 'Freier Lauf',
      'Pacer pace': 'Pacer-Tempo',
      'Intervals': 'Intervalle',
      'CADENCE METRONOME (SPM)': 'SCHRITTFREQUENZ-METRONOM (SPM)',
      'OFF': 'AUS',
      '{spm} SPM': '{spm} SPM',
      'Off': 'Aus',
      'RUN NOW': 'JETZT LOSLAUFEN',
      'Audio Coach & Pacing': 'Audio-Coach & Pacing',
      'Voice pace cues and cadence metronome':
          'Sprachansagen und Schrittfrequenz-Metronom',
      'Smart Audio Ducking': 'Intelligentes Audio-Ducking',
      'Music automatically lowers to 20% during split and pace alerts.':
          'Musik wird bei Split- und Tempoansagen automatisch auf 20 % abgesenkt.',
      'STEP CADENCE METRONOME (SPM)': 'SCHRITTFREQUENZ-METRONOM (SPM)',
      'Sample cue: Pace four fifty-five per kilometer, staying in zone two.':
          'Testansage: Tempo vier fünfundfünfzig pro Kilometer, Zone zwei halten.',
      'Speaking...': 'Spreche...',
      'Test voice cue (TTS)': 'Sprachansage testen (TTS)',
      'Pacer & split calculator': 'Pacer- & Split-Rechner',
      'Convert splits and target race times': 'Splits und Zielzeiten umrechnen',
      'Audio coach': 'Audio-Coach',
      'Voice pace and heart-rate zone alerts':
          'Sprachansagen zu Tempo und Herzfrequenzzonen',
      'Route planner': 'Routenplaner',
      "Maps and loops for today's run": 'Karten und Runden für heute',
      'RUNNING TOOLS': 'LAUF-WERKZEUGE',
      'More metrics & activity': 'Weitere Metriken & Aktivität',
      'Pro Lab & Tools': 'Pro Lab & Werkzeuge',
      'Deep performance labs, biofeedback & command deck':
          'Leistungslabore, Biofeedback & Command Deck',
      'More metrics & recent activity': 'Weitere Metriken & letzte Aktivität',
      'Load • Predictor • Shoes • Smartwatch':
          'Belastung • Prognose • Schuhe • Uhr',
      'Adjust today': 'Heute anpassen',
      'Fuel: {hint}': 'Energie: {hint}',
      "On today's schedule": 'Heute geplant',
      'DISTANCE': 'DISTANZ',
      'TARGET PACE': 'ZIELTEMPO',
      'EST. TIME': 'GESCH. ZEIT',
      'ALERT: ELEVATED NIGHTTIME RESPIRATION': 'WARNUNG: ERHÖHTE NACHTATMUNG',
      'COACH ADAPTATION: LOW RECOVERY ({score}%)':
          'COACH-ANPASSUNG: NIEDRIGE ERHOLUNG ({score}%)',
      'Overnight respiratory rate suggests possible illness. Hard training is not recommended.':
          'Die nächtliche Atemfrequenz deutet auf eine mögliche Infektion hin. Hartes Training wird nicht empfohlen.',
      'Your autonomic nervous system shows high fatigue. We recommend an easy recovery jog or activating your Rest Shield today.':
          'Dein autonomes Nervensystem zeigt starke Ermüdung. Wir empfehlen einen lockeren Lauf oder den Ruheschild.',
      'Switch to Z1 jog': 'Auf Z1-Lauf wechseln',
      'Activate rest shield': 'Ruheschild aktivieren',
      'Start workout': 'Training starten',
      'RECOVERY SHIELD': 'ERHOLUNGSSCHILD',
      'SUPERCOMPENSATION': 'SUPERKOMPENSATION',
      'Your body is supercompensating fatigue and building mitochondria today.':
          'Dein Körper superkompensiert heute Ermüdung und baut Mitochondrien auf.',
      'Recovery Shield active. Muscle fibers and cellular enzymes are adapting recent training load into higher fitness today. Take full rest or opt for an easy shakeout jog by feel.':
          'Erholungsschild aktiv. Muskelfasern und Enzyme passen die Belastung an. Gönn dir volle Ruhe oder einen lockeren Lauf nach Gefühl.',
      'Recovery & Sleep': 'Erholung & Schlaf',
      'Quality protein, hydration, and deep sleep for anabolic restoration.':
          'Hochwertiges Protein, Hydration und tiefer Schlaf für die Regeneration.',
      'Easy recovery shakeout': 'Lockerer Erholungslauf',
      'Zone 1 (below 65% HRmax) to flush metabolites and stimulate blood flow.':
          'Zone 1 (unter 65 % HFmax) zum Abbau von Metaboliten.',
      'Start free run': 'Freien Lauf starten',
      'Training Plan': 'Trainingsplan',
      'WEEKLY VOLUME': 'WOCHENUMFANG',
      '0 RUNS': '0 LÄUFE',
      'No run logged today yet. Recovery in progress.':
          'Heute noch kein Lauf erfasst. Erholung läuft.',
      'No workout recorded on this day.':
          'An diesem Tag wurde kein Training erfasst.',
      'Go run': 'Loslaufen',
      'Weekly goal': 'Wochenziel',
      'Weekly distance goal': 'Wöchentliches Distanzziel',
      'RECENT ACTIVITY': 'LETZTE AKTIVITÄT',
      'Fully recovered • Ready for load':
          'Vollständig erholt • Bereit für Belastung',
      'Post-run recovery: {hours}h remaining':
          'Erholung nach Lauf: noch {hours} Std.',
      'FIRST RUN': 'ERSTER LAUF',
      'Ready': 'Bereit',
      'Head out for your first run': 'Starte deinen ersten Lauf',
      'Track your route, pace, and heart rate with Runcyra GPS or import past activities from Strava, Garmin, or GPX files.':
          'Zeichne Strecke, Tempo und Puls mit Runcyra GPS auf oder importiere Aktivitäten von Strava, Garmin oder GPX.',
      'Start GPS run': 'GPS-Lauf starten',
      'Log workout manually': 'Training manuell eintragen',
      'Start Run': 'Lauf starten',
      'Tools': 'Werkzeuge',
      'Ad-free experience': 'Komplett werbefrei',
      'Removes all AdMob banners, interstitials, and sponsored video placements.':
          'Entfernt alle AdMob-Banner, Interstitials und gesponserten Video-Anzeigen.',
      'Double Sync & XP Boost': 'Double Sync & XP Boost',
      'Double recovery speed and Energy Coins from calories burned in real training.':
          'Doppelte Erholung und Energy Coins aus verbrannten Kalorien beim echten Training.',
      'Weather & Unlimited Logging': 'Wetter & unbegrenztes Logging',
      'Live meteorological insights for every workout without daily limits.':
          'Live-Wetterdaten für jedes Training ohne tägliche Limits.',
      'Advanced training metrics': 'Erweiterte Trainingsmetriken',
      'Pace zones, VO2max estimates, recovery readiness, and detailed load analysis.':
          'Tempozonen, VO2max-Schätzungen, Erholungswerte und detaillierte Belastungsanalysen.',
      'Satellite & terrain maps': 'Satelliten- & Geländekarten',
      'Satellite imagery, topographic layers, and a personal heatmap of all your runs.':
          'Satellitenbilder, topografische Ebenen und persönliche Heatmap deiner Läufe.',
      'Widget Studio Pro': 'Widget Studio Pro',
      'Create and export high-resolution 9:16 run infographics for social sharing.':
          'Erstelle und exportiere hochauflösende 9:16-Lauf-Infografiken.',
      'All PLUS benefits included': 'Alle PLUS-Vorteile inklusive',
      'Zero ads, XP boost, and unlimited workout logging without restrictions.':
          'Keine Werbung, XP-Boost und unbegrenzte Trainingsaufzeichnung.',
      'All PRO & PLUS benefits included': 'Alle PRO- & PLUS-Vorteile inklusive',
      'Complete ad-free experience, satellite maps, Widget Studio, and XP boosters.':
          'Komplett werbefrei, Satellitenkarten, Widget Studio und XP-Booster.',
      'Bioenergetics & Lactate Models': 'Bioenergetik & Laktatmodelle',
      'Peronnet-Thibault metabolic curves, anaerobic capacity, and race predictions.':
          'Peronnet-Thibault-Stoffwechselkurven, anaerobe Kapazität und Wettkampfprognosen.',
      'VIP Olympic Gold Status': 'VIP Gold-Olympia-Status',
      'Gold leaderboard styling and an exclusive champion badge on your profile.':
          'Goldene Ranglisten-Anzeige und exklusives Champion-Abzeichen im Profil.',
      'Monthly Diamonds & Coins Grant': 'Monatliche Diamanten & Coins',
      '500 diamonds + 50,000 Energy Coins every month to unlock premium gear.':
          '500 Diamanten + 50.000 Energy Coins jeden Monat für Premium-Ausrüstung.',
      'Purchase failed or was cancelled. Please try again.':
          'Kauf fehlgeschlagen oder abgebrochen. Bitte erneut versuchen.',
      'Purchase was cancelled.': 'Kauf wurde abgebrochen.',
      'Disable Offline Mode to verify your account before subscribing.':
          'Deaktiviere den Offline-Modus, um dein Konto vor dem Abo zu verifizieren.',
      'Disable Offline Mode to verify your account before restoring purchases.':
          'Deaktiviere den Offline-Modus, um dein Konto vor der Wiederherstellung zu verifizieren.',
      'Go Online & Retry': 'Online gehen & erneut',
      'Account verification expired. Re-verify your sign-in to complete the subscription.':
          'Kontoverifizierung abgelaufen. Bitte melde dich für das Abo erneut an.',
      'Account verification expired. Re-verify your sign-in to restore purchases.':
          'Kontoverifizierung abgelaufen. Bitte melde dich zur Wiederherstellung erneut an.',
      'Re-verify': 'Erneut prüfen',
      'No previous purchases found to restore.':
          'Keine früheren Käufe zum Wiederherstellen gefunden.',
      'Welcome to the top! Your Runcyra ELITE account is now active. Enjoy bioenergetic models, your VIP badge, and monthly diamonds.':
          'Willkommen an der Spitze! Dein Runcyra ELITE-Konto ist aktiv. Nutze Bioenergetik-Modelle, VIP-Abzeichen und monatliche Diamanten.',
      'Your Runcyra PRO account is now active! Enjoy advanced training metrics, premium maps, and Widget Studio.':
          'Dein Runcyra PRO-Konto ist aktiv! Genieße erweiterte Metriken, Premium-Karten und Widget Studio.',
      'Your Runcyra PLUS account is now active! Enjoy a completely ad-free experience with a 2x XP boost.':
          'Dein Runcyra PLUS-Konto ist aktiv! Trainiere komplett werbefrei mit 2x XP-Boost.',
      'Welcome to {tier}!': 'Willkommen bei {tier}!',
      'START RUNNING': 'LOSLAUFEN',
      'Billed annually': 'Jährliche Abrechnung',
      'Instant access to every feature in your selected plan.':
          'Sofortiger Zugriff auf alle Funktionen deines gewählten Tarifs.',
      'Cancel in two taps with no commitments or hidden fees.':
          'Kündigung mit zwei Tipps ohne Bindung oder versteckte Gebühren.',
      'Risk-free': 'Ohne Risiko',
      'Full subscription control directly in the App Store.':
          'Volle Abo-Kontrolle direkt im App Store.',
      'Full subscription control directly in Google Play.':
          'Volle Abo-Kontrolle direkt in Google Play.',
      'HOW ACTIVATION WORKS': 'SO FUNKTIONIERT DIE AKTIVIERUNG',
      'Could not open the link.': 'Link konnte nicht geöffnet werden.',
      'Absolute athletic peak': 'Absoluter sportlicher Gipfel',
      'Step up to elite': 'Geh den Schritt zur Elite',
      'Run without distractions': 'Laufe ohne Ablenkung',
      'Runcyra ELITE': 'Runcyra ELITE',
      'Exclusive VIP access with bioenergetic analysis, lactate models, and monthly diamonds.':
          'Exklusiver VIP-Zugang mit Bioenergetik, Laktatmodellen und monatlichen Diamanten.',
      'Unlock complete scientific training, premium maps, and unlimited widgets.':
          'Schalte wissenschaftliches Training, Premium-Karten und unbegrenzte Widgets frei.',
      'Remove ads and earn XP boosts for every kilometer burned.':
          'Werbung entfernen und XP-Boosts für jeden Kilometer sichern.',
      'Monthly': 'Monatlich',
      'Yearly': 'Jährlich',
      'See store price': 'Store-Preis anzeigen',
      '/ year': '/ Jahr',
      '/ month': '/ Monat',
      'Restore purchases': 'Käufe wiederherstellen',
      'Terms of Use': 'Nutzungsbedingungen',
      'Manage subscription in App Store': 'Abo im App Store verwalten',
      'Manage subscription in Google Play': 'Abo in Google Play verwalten',
      'Subscription information: Payment will be charged to your Apple ID account at confirmation of purchase. Subscription automatically renews unless auto-renew is turned off at least 24 hours before the end of the current billing period. Your account will be charged for renewal within 24 hours prior to the end of the current period. You can manage or cancel your subscription anytime in your App Store account settings.':
          'Abo-Informationen: Die Zahlung wird bei Kaufbestätigung über dein Apple-ID-Konto abgerechnet. Das Abo verlängert sich automatisch, sofern die automatische Verlängerung nicht mindestens 24 Stunden vor Ablauf des aktuellen Zeitraums deaktiviert wird.',
      'Subscription information: Payment will be charged to your Google Play account at confirmation of purchase. Subscription automatically renews unless auto-renew is turned off at least 24 hours before the end of the current billing period. Your account will be charged for renewal within 24 hours prior to the end of the current period. You can manage or cancel your subscription anytime in your Google Play account settings.':
          'Abo-Informationen: Die Zahlung wird bei Kaufbestätigung über dein Google-Play-Konto abgerechnet. Das Abo verlängert sich automatisch, sofern die automatische Verlängerung nicht mindestens 24 Stunden vor Ablauf des aktuellen Zeitraums deaktiviert wird.',
      'Secure payment processing • Cancel anytime':
          'Sichere Zahlungsabwicklung • Jederzeit kündbar',
      'ACTIVATE RUNCYRA ELITE': 'RUNCYRA ELITE AKTIVIEREN',
      'ACTIVATE RUNCYRA PRO': 'RUNCYRA PRO AKTIVIEREN',
      'ACTIVATE RUNCYRA PLUS': 'RUNCYRA PLUS AKTIVIEREN',
      'SIMULATION MODE': 'SIMULATIONSMODUS',
      'Modeled telemetry for educational exploration — pair a live sensor for measured readings.':
          'Modellierte Telemetrie zur Veranschaulichung — kopple einen Live-Sensor für echte Messwerte.',
      'Plan': 'Plan',
      'Routes': 'Routen',
      'Journal': 'Tagebuch',
      'Add meal': 'Mahlzeit hinzufügen',
      'Options': 'Optionen',
      "TODAY'S HYDRATION": 'HEUTIGE HYDRATION',
      'Remove hydration log': 'Hydrationseintrag entfernen',
      'Meal': 'Mahlzeit',
      'Recipes': 'Rezepte',
      'Targets': 'Ziele',
      'RACE NUTRITION & STRATEGY': 'WETTKAMPF-ERNÄHRUNG & STRATEGIE',
      'Carb, gel & hydration calculator':
          'Kohlenhydrat-, Gel- & Hydrationsrechner',
      'TARGET INTAKE': 'ZIELZUFUHR',
      'SWEAT SODIUM': 'SCHWEISS-NATRIUM',
      'Individual': 'Individuell',
      'CARB LOADING': 'CARB-LOADING',
      '3 days': '3 Tage',
      'Race strategy & carbs': 'Wettkampfstrategie & Kohlenhydrate',
      'Meal type': 'Mahlzeittyp',
      'Quantity': 'Menge',
      'Recalculated calories:': 'Berechnete Kalorien:',
      'SPORTS FUEL • {type}': 'SPORT-ENERGIE • {type}',
      'Apply targets for today': 'Ziele für heute übernehmen',
      "Sports targets for today's training have been applied.":
          'Sportziele für das heutige Training wurden übernommen.',
      'Check your connection or try reloading your profile.':
          'Prüfe deine Verbindung oder lade dein Profil erneut.',
      'My training QR code': 'Mein Trainings-QR-Code',
      'Loading history...': 'Verlauf wird geladen...',
      'Loading equipment stats...': 'Ausrüstungsstatistiken werden geladen...',
      'Custom profile': 'Eigenes Profil',
      'Fitness & recovery, Readiness: {value}':
          'Fitness & Erholung, Bereitschaft: {value}',
      'Awaiting data': 'Wartet auf Daten',
      '{count} pairs': '{count} Paare',
      'Diagnostics & Tests': 'Diagnostik & Tests',
      'Settings & Connected Services': 'Einstellungen & verbundene Dienste',
      '{years} yrs': '{years} Jahre',
      'Change profile photo': 'Profilfoto ändern',
      'Edit name': 'Name bearbeiten',
      'Profile settings': 'Profileinstellungen',
      'Followers': 'Follower',
      'Search settings...': 'Einstellungen durchsuchen...',
      'Clear filter': 'Filter löschen',
      'Redirect succeeded, but the authorization code could not be exchanged for an access token:':
          'Weiterleitung erfolgreich, aber der Autorisierungscode konnte nicht gegen ein Zugriffstoken eingetauscht werden:',
      'Most common cause: Strava rejected app verification (Client Secret expired or was regenerated on strava.com), or the local backend server is not running.':
          'Häufigste Ursache: Strava hat die App-Verifizierung abgelehnt (Client Secret abgelaufen oder auf strava.com neu generiert) oder der lokale Backend-Server läuft nicht.',
      'Enter Client Secret': 'Client Secret eingeben',
      'Strava Client Secret': 'Strava Client Secret',
      'Enter the current Client Secret from your Strava developer account (strava.com/settings/api):':
          'Gib das aktuelle Client Secret aus deinem Strava-Entwicklerkonto (strava.com/settings/api) ein:',
      'Paste Client Secret code': 'Client-Secret-Code einfügen',
      'Strava Client Secret saved successfully! Try authorizing again.':
          'Strava Client Secret erfolgreich gespeichert! Versuche die Autorisierung erneut.',
      'Connect {service}': '{service} verbinden',
      'Choose a pairing method to sync steps, sleep, HRV, and workouts.':
          'Wähle eine Kopplungsmethode für Schritte, Schlaf, HFV und Trainings.',
      'Allow access to {service}': 'Zugriff auf {service} erlauben',
      'Sandbox test mode': 'Sandbox-Testmodus',
      '{service} connected successfully (Sandbox mode).':
          '{service} erfolgreich verbunden (Sandbox-Modus).',
      'Error connecting {service}: {error}':
          'Fehler beim Verbinden von {service}: {error}',
      'Disconnect {service}?': '{service} trennen?',
      'Stops syncing biometric data and workouts from {service}. Previously stored data in the app will be preserved.':
          'Stoppt die Synchronisierung biometrischer Daten und Trainings von {service}. Zuvor gespeicherte Daten bleiben in der App erhalten.',
      'Disconnect {service}': '{service} trennen',
      'No section matches "{query}"': 'Kein Bereich passt zu „{query}“',
      'Help & Support': 'Hilfe & Support',
      'Support: {email}': 'Support: {email}',
      '({sign}{grade}% grade)': '({sign}{grade}% Steigung)',
      '+{km} km added to {name}': '+{km} km zu {name} hinzugefügt',
      'AHEAD': 'VORAUS',
      'AVG PACE': 'Ø TEMPO',
      'Actionable Nutrition Cues': 'Konkrete Ernährungshinweise',
      'Active & synced': 'Aktiv & synchronisiert',
      'Active bike for ride': 'Aktives Fahrrad für Ausfahrt',
      'Active guided route {name}': 'Aktive geführte Route {name}',
      'Active shoes for run': 'Aktive Laufschuhe',
      'Activity': 'Aktivität',
      'Add a new bike': 'Neues Fahrrad hinzufügen',
      'Add active shoes': 'Aktive Schuhe hinzufügen',
      'Add bike': 'Fahrrad hinzufügen',
      'Add new running shoes': 'Neue Laufschuhe hinzufügen',
      'Add new shoes': 'Neue Schuhe hinzufügen',
      'Add running shoes': 'Laufschuhe hinzufügen',
      'Auto-Pause active — waiting for movement':
          'Auto-Pause aktiv — warte auf Bewegung',
      'Automatically links to recording and wear tracking.':
          'Wird automatisch mit Aufzeichnung und Verschleiß verknüpft.',
      'BEHIND': 'ZURÜCK',
      'Back to workout': 'Zurück zum Training',
      'Bike name': 'Fahrradname',
      'CADENCE': 'KADENZ',
      'CADENCE METRONOME': 'KADENZ-METRONOM',
      'Capture rejected by anti-cheat.':
          'Eroberung durch Anti-Cheat abgelehnt.',
      'Center map on location': 'Karte auf Standort zentrieren',
      'Connect HR chest strap (BLE)': 'HF-Brustgurt verbinden (BLE)',
      'Discard workout recording': 'Aufzeichnung verwerfen',
      'Distance will be automatically added to the selected bike after saving.':
          'Nach dem Speichern wird die Distanz automatisch dem gewählten Fahrrad gutgeschrieben.',
      'Distance will be automatically added to the selected shoes after saving.':
          'Nach dem Speichern wird die Distanz automatisch den gewählten Schuhen gutgeschrieben.',
      'ELEVATION': 'HÖHENMETER',
      'EMPIRE EXPANDED!': 'REICH ERWEITERT!',
      'Elliptical': 'Crosstrainer',
      'Enable Live Beacon': 'Live Beacon aktivieren',
      'Export GPX': 'GPX exportieren',
      'Failed to save gear: {error}':
          'Ausrüstung konnte nicht gespeichert werden: {error}',
      'Finish workout?': 'Training beenden?',
      'Football': 'Fußball',
      'Free run (no intervals)': 'Freier Lauf (ohne Intervalle)',
      'GPX export failed: {error}': 'GPX-Export fehlgeschlagen: {error}',
      'GPX file does not contain a valid route.':
          'GPX-Datei enthält keine gültige Route.',
      'GPX import failed: {error}': 'GPX-Import fehlgeschlagen: {error}',
      'GPX route: {name}': 'GPX-Route: {name}',
      'Guided route "{name}" active ({km} km)':
          'Geführte Route „{name}“ aktiv ({km} km)',
      'HEART RATE': 'HERZFREQUENZ',
      'Hide map': 'Karte ausblenden',
      'Hike': 'Wandern',
      'Hold to finish': 'Zum Beenden halten',
      'Hold to finish ({s}s)': 'Halten zum Beenden ({s}s)',
      'Hold to unlock': 'Zum Entsperren halten',
      'Hydration & climate strategy': 'Hydrations- & Klimastrategie',
      'Import GPX file': 'GPX-Datei importieren',
      'Interrupted run found': 'Unterbrochener Lauf gefunden',
      'Interval guide': 'Intervall-Guide',
      'LOCKED • AUTO-PAUSE': 'GESPERRT • AUTO-PAUSE',
      'Lap (LAP)': 'Runde (LAP)',
      'Lap {label} recorded': 'Runde {label} erfasst',
      'Leave screen': 'Bildschirm verlassen',
      'Leave this screen? Recording will continue in the background or you can stop it.':
          'Bildschirm verlassen? Die Aufzeichnung läuft im Hintergrund weiter oder kann gestoppt werden.',
      'Live Beacon ({status})': 'Live Beacon ({status})',
      'Live Beacon requires an active backend and internet connection.':
          'Live Beacon erfordert eine aktive Backend- und Internetverbindung.',
      'Live Beacon stopped.': 'Live Beacon gestoppt.',
      'Live sharing on route': 'Live-Freigabe auf der Strecke',
      'Lock': 'Sperren',
      'Loop closed • +{area}': 'Runde geschlossen • +{area}',
      'Mountain Bike': 'Mountainbike',
      'Movement resumed — tracking continues':
          'Bewegung erkannt — Aufzeichnung läuft weiter',
      'NEW TERRITORY CAPTURED!': 'NEUES GEBIET EROBERT!',
      'Next 1.0 km split: {m} / 1000 m': 'Nächster 1.0-km-Split: {m} / 1000 m',
      'No gear selected': 'Keine Ausrüstung gewählt',
      'No saved routes yet. Save one in Route Planner or upload a GPX file above.':
          'Noch keine gespeicherten Routen. Speichere eine im Routenplaner oder lade oben eine GPX-Datei hoch.',
      'Off +{m} m': 'Abseits +{m} m',
      'Off route ({meters} m). Return to line.':
          'Abseits der Route ({meters} m). Kehre auf die Linie zurück.',
      'Offline – location not sent': 'Offline – Standort nicht gesendet',
      'PACE': 'TEMPO',
      'PAUSED': 'PAUSIERT',
      'Planned route': 'Geplante Route',
      'Please enter gear name.': 'Bitte Namen der Ausrüstung eingeben.',
      'RECORDING RUN': 'LAUF-AUFZEICHNUNG',
      'RUN CADENCE': 'LAUFKADENZ',
      'Race Pacing Strategizer': 'Wettkampf-Tempoplaner',
      'Race pace strategy': 'Wettkampf-Tempostrategie',
      'Recommended lifespan (km)': 'Empfohlene Laufleistung (km)',
      'Remaining {rem} km of {tot} km': 'Noch {rem} km von {tot} km',
      'Rename': 'Umbenennen',
      'Rename route': 'Route umbenennen',
      'Rep {index}/{total}': 'Intervall {index}/{total}',
      'Resume': 'Fortsetzen',
      'Resumed unfinished workout ({km} km). Tap Resume.':
          'Unvollständiges Training wiederhergestellt ({km} km). Tippe auf Fortsetzen.',
      'Ride': 'Radfahren',
      'Route export {name} ({km} km) from RUNCYRA.':
          'Routenexport {name} ({km} km) aus RUNCYRA.',
      'Route name': 'Routenname',
      'Rowing': 'Rudern',
      'Run': 'Laufen',
      'Running dynamics lab': 'Laufdynamik-Labor',
      'SCREEN LOCKED': 'BILDSCHIRM GESPERRT',
      'SPLITS (KM)': 'ZWISCHENZEITEN (KM)',
      'Save gear': 'Ausrüstung speichern',
      'Saved Routes & GPX': 'Gespeicherte Routen & GPX',
      'Select Distance': 'Distanz wählen',
      'Select a route for live map navigation or upload your own GPX.':
          'Wähle eine Route für Live-Kartennavigation oder lade deine GPX-Datei hoch.',
      'Select a structured workout with automatic work and recovery countdown.':
          'Wähle ein strukturiertes Training mit automatischem Intervall- und Erholungs-Countdown.',
      'Select active shoes or bike for recording':
          'Aktive Schuhe oder Fahrrad für Aufzeichnung wählen',
      'Select interval workout': 'Intervalltraining wählen',
      'Select saved route or import GPX':
          'Gespeicherte Route wählen oder GPX importieren',
      'Set as default': 'Als Standard festlegen',
      'Share Live Beacon link': 'Live-Beacon-Link teilen',
      'Shoe model': 'Schuhmodell',
      'Show map': 'Karte anzeigen',
      'Skating': 'Skaten',
      'Skiing': 'Skifahren',
      'Smart Hydration & Climate': 'Smarte Hydration & Klima',
      'Snowboarding': 'Snowboarden',
      'Stay': 'Bleiben',
      'Stealing from rival +{area}': 'Von Rivalen übernehmen +{area}',
      'Stop Live Beacon': 'Live Beacon stoppen',
      'Stops GPS recording and saves the workout to your journal ({km} km, {duration}).':
          'Beendet die GPS-Aufzeichnung und speichert das Training im Tagebuch ({km} km, {duration}).',
      'Strategy Blueprint': 'Strategie-Vorlage',
      'Strength Training': 'Krafttraining',
      'Swim': 'Schwimmen',
      'Switch map to dark mode': 'Karte in Dunkelmodus umschalten',
      'Switch map to light mode': 'Karte in Hellmodus umschalten',
      'Sync error': 'Synchronisationsfehler',
      'Syncing location...': 'Standort wird synchronisiert...',
      'TARGET PACE (PACER)': 'ZIELTEMPO (PACER)',
      'TERRITORY STOLEN FROM RIVAL!': 'GEBIET VOM RIVALEN ÜBERNOMMEN!',
      'TIME': 'ZEIT',
      'Tactical race plan': 'Taktischer Rennplan',
      'Target Time': 'Zielzeit',
      'Target {pace}': 'Ziel {pace}',
      'To close: {m} m • ~{area}': 'Bis Schluss: {m} m • ~{area}',
      'Track 400m tactics': '400m-Bahntaktik',
      'Trail Run': 'Trailrun',
      'VOICE AI COACH': 'SPRACH-AI-COACH',
      'Voice AI coach disabled': 'Sprach-AI-Coach deaktiviert',
      'Voice AI coach enabled (splits & pace cues)':
          'Sprach-AI-Coach aktiviert (Splits & Tempohinweise)',
      'Voice AI coach off': 'Sprach-AI-Coach aus',
      'Voice AI coach on': 'Sprach-AI-Coach an',
      'Walk': 'Gehen',
      'Warning, you are off the planned route!':
          'Achtung, du bist abseits der geplanten Route!',
      'Wind aero radar': 'Wind-Aero-Radar',
      'Workout': 'Training',
      'Workout options': 'Trainingsoptionen',
      'Workout recording in progress': 'Trainingsaufzeichnung läuft',
      'Yes, finish & save': 'Ja, beenden & speichern',
      'Yoga': 'Yoga',
      'e.g. Canyon Aeroad CF': 'z. B. Canyon Aeroad CF',
      'e.g. Nike Pegasus 41': 'z. B. Nike Pegasus 41',
      '{count} splits': '{count} Splits',
      '{meters} m left in interval': 'Noch {meters} m im Intervall',
      '{meters} meters remaining!': 'Noch {meters} Meter!',
      '{name} is cheering you on!': '{name} feuert dich an!',
      '{name} saved and set for this workout':
          '{name} gespeichert und für dieses Training gesetzt',
      '{s}s ahead of target pace': '{s}s vor Zieltempo',
      '{s}s behind target pace': '{s}s hinter Zieltempo',
    },
    'es': <String, String>{
      'World Athletics': 'Atletismo Mundial',
      'Athletics': 'Atletismo',
      'Main': 'Principal',
      'Training': 'Entrenamiento',
      'Nutrition': 'Nutrición',
      'Game mode': 'Modo de juego',
      'Game Mode': 'Modo de juego',
      'Profile': 'Perfil',
      'Settings': 'Ajustes',
      'System language': 'Idioma del sistema',
      'Language': 'Idioma',
      'Choose the app language. The change applies immediately across the app.':
          'Elige el idioma de la app. El cambio se aplica inmediatamente en toda la app.',
      'GENERAL': 'GENERAL',
      'ACCOUNT': 'CUENTA',
      'CONNECTED APPS': 'APPS CONECTADAS',
      'ABOUT': 'ACERCA DE',
      'Google Sign-In': 'Iniciar sesión con Google',
      'Sign in with Google': 'Iniciar sesión con Google',
      'Sign out': 'Cerrar sesión',
      'Restore data': 'Restaurar datos',
      'Connected': 'Conectado',
      'Disconnected': 'Desconectado',
      'Connect': 'Conectar',
      'Disconnect': 'Desconectar',
      'Overview': 'Resumen',
      'Distance': 'Distancia',
      'Duration': 'Duración',
      'Pace': 'Ritmo',
      'Power': 'Potencia',
      'Speed': 'Velocidad',
      'Heart Rate': 'Frecuencia cardíaca',
      'Calories': 'Calorías',
      'Save': 'Guardar',
      'Cancel': 'Cancelar',
      'Close': 'Cerrar',
      'Share': 'Compartir',
      // Icon-only controls carry their label as a tooltip, and that tooltip
      // is what a screen reader announces. Without these entries every one
      // of them stays English.
      'Back': 'Atrás',
      'Forward': 'Adelante',
      'Help': 'Ayuda',
      'Send': 'Enviar',
      'More information': 'Más información',
      'Notifications': 'Notificaciones',
      'Sound on': 'Activar sonido',
      'Pause': 'Pausa',
      'Bluetooth': 'Bluetooth',
      'Enter fullscreen': 'Pantalla completa',
      'Exit fullscreen': 'Salir de pantalla completa',
      'Collapse': 'Contraer',
      'Expand': 'Expandir',
      'Bookmark': 'Guardar',
      'Favourite': 'Favorito',
      'Scan code': 'Escanear código',
      'Connection': 'Conexión',
      'Spatial audio': 'Audio espacial',
      'Sensors': 'Sensores',
      'Insights': 'Análisis',
      'Lab': 'Laboratorio',
      'Previous month': 'Mes anterior',
      'Next month': 'Mes siguiente',
      'More options': 'Más opciones',
      'Confirm': 'Confirmar',
      'Previous': 'Anterior',
      'Next': 'Siguiente',
      'Previous week': 'Semana anterior',
      'Next week': 'Semana siguiente',
      'Previous day': 'Día anterior',
      'Next day': 'Día siguiente',
      'My location': 'Mi ubicación',
      'Fantasy pick': 'Elección fantasy',
      'Presets': 'Ajustes guardados',
      'Reset': 'Restablecer',
      'Open': 'Abrir',
      'Decrease': 'Reducir',
      'Increase': 'Aumentar',
      'Add water': 'Añadir agua',
      // Bulk UI localisation pass.
      '2 LIVE': '2 EN VIVO',
      '30-Day Workload Trend': 'Tendencia de carga de 30 días',
      '36h Carb Load Strategy': 'Estrategia de carga de carbohidratos 36h',
      '3D Campus World': 'Mundo del campus 3D',
      '3D Coach Core': 'Núcleo del entrenador 3D',
      '6 ads total today. The first one pays 50 XP, then five more pay 10 XP each.':
          'Hoy hay 6 anuncios en total. El primero da 50 XP y los otros cinco, 10 XP cada uno.',
      '9:16 AI REEL / STORY STUDIO': '9:16 ESTUDIO AI DE REELS / STORIES',
      'A coach week should be staged, not merely survived.':
          'Una semana de entrenador se dirige, no simplemente se sobrevive.',
      'A day arranged around leverage, not around empty hours.':
          'Un día construido en torno a lo que tiene impacto, no en torno a horas vacías.',
      'A denser badge wall with cleaner category progress, faster scanning and a more collectible feel.':
          'Un muro de insignias más denso, con progreso por categorías más claro, lectura más rápida y una sensación más coleccionable.',
      'A live rival card appears as soon as the leaderboard has another athlete near your lane.':
          'En cuanto la clasificación tenga a otro atleta cerca de tu calle, aparecerá una tarjeta de rival en directo.',
      'A premium progression system for PBs, calibrated by event type and current performance banding.':
          'Un sistema premium de progresión para PBs, calibrado según el tipo de prueba y tu banda de rendimiento actual.',
      'A quick newsroom briefing on what dominates this feed right now, which source is carrying the most weight, and how much of it you already marked to revisit.':
          'Un briefing rápido de la redacción sobre lo que domina este feed ahora mismo, qué fuente pesa más y cuánto de ello ya marcaste para revisar.',
      'A strong activity detail should not stop at interpretation. It should make the next smart action obvious.':
          'Un buen detalle de actividad no debería quedarse en la interpretación. Debería hacer obvio el siguiente paso inteligente.',
      'A strong game hub should always make the next return visit feel obvious: one more session, one more meet, one more rival gap to close.':
          'Un buen centro de juego siempre debe hacer que la próxima visita parezca obvia: una sesión más, una competición más, una diferencia más con un rival que cerrar.',
      'A strong plan is not just physiologically smart. It also survives real weeks, protects key sessions, and recovers quickly when things slip.':
          'Un buen plan no solo es inteligente a nivel fisiológico. También sobrevive a semanas reales, protege las sesiones clave y se recupera rápido cuando algo se tuerce.',
      'A stronger game loop should summarize what shifted while you were away instead of dropping you back into the academy cold.':
          'Un bucle de juego más sólido debería resumir lo que cambió mientras no estabas, en lugar de devolverte a la academia sin contexto.',
      'A tighter read on where the academy is pushing right now, from event identity to rank pressure.':
          'Una lectura más precisa de hacia dónde empuja la academia ahora mismo, desde la identidad de tu prueba hasta la presión del ranking.',
      'ABORTOVAT': 'ABORTAR',
      'AI Fueling Coach': 'Coach de energía AI',
      'AI Shoewise Route Planner': 'Planificador de rutas AI Shoewise',
      'AI Supercompensation': 'Supercompensador IA',
      'EXPONENTIAL\n(Scientific)': 'EXPONENCIAL\n(Científico)',
      'LINEAR\n(Classic)': 'LINEAL\n(Clásico)',
      'STEP\n(Drop)': 'ESCALONADO\n(Brusco)',
      'DAYS UNTIL RACE': 'DÍAS HASTA LA CARRERA',
      'CURRENT FITNESS (CTL)': 'FORMA FÍSICA ACTUAL (CTL)',
      'CURRENT FATIGUE (ATL)': 'FATIGA ACTUAL (ATL)',
      'PROJECTED FITNESS BIOMETRICS': 'BIOMETRÍA DE FORMA PROYECTADA',
      'AI TAPERING RECOMMENDATIONS': 'RECOMENDACIONES DE TAPERING DE IA',
      'ANALYSIS AND RECOMMENDED PROTOCOL': 'ANÁLISIS Y PROTOCOLO RECOMENDADO',
      'Reset to my actual data': 'Restablecer a mis datos reales',
      'EXPONENTIAL TAPER': 'TAPERING EXPONENCIAL',
      'LINEAR TAPER': 'TAPERING LINEAL',
      'STEP TAPER': 'TAPERING ESCALONADO',
      'ATHLETICS PB STORY': 'HISTORIA PB DE ATLETISMO',
      'AUTONOMIC NERVOUS SYSTEM RECOVERY':
          'RECUPERACIÓN DEL SISTEMA NERVIOSO AUTÓNOMO',
      'Academy Vitals': 'Signos vitales de la academia',
      'Academy pulse': 'Pulso de la academia',
      'Accept Result': 'Aceptar resultado',
      'Acceptable Use': 'Uso aceptable',
      'Acceptance of Terms': 'Aceptación de los términos',
      'Action Potential AP': 'Potencial de acción AP',
      'Action Steps': 'Pasos a seguir',
      'Active Co-op Challenges': 'Desafíos cooperativos activos',
      'Active Source Layer': 'Capa de fuentes activa',
      'Active filters': 'Filtros activos',
      'Activity Feed': 'Feed de actividad',
      'just now': 'hace un momento',
      'Friend': 'Amigo',
      'Activity saved to training log':
          'Actividad guardada en el registro de entrenamiento',
      'Activity type': 'Tipo de actividad',
      'Acute-to-Chronic Ratio': 'Ratio agudo-crónico',
      'Adaptation opportunities': 'Oportunidades de adaptación',
      'Adaptation scorecard': 'Balance de adaptación',
      'Add & Continue': 'Añadir & continuar',
      'Add Equipment': 'Añadir equipamiento',
      'Add More Equipment': 'Añadir más equipamiento',
      'Add Nutrition': 'Añadir nutrición',
      'Add Record': 'Añadir registro',
      'Add another discipline': 'Añadir otra disciplina',
      'Add first record': 'Añadir el primer registro',
      'Add shoes, spikes, and bikes, then link them to activities so every kilometer is tracked automatically.':
          'Añade zapatillas, clavos y bicicletas y vincúlalos a las actividades para que cada kilómetro se registre automáticamente.',
      'Add your own item to the database and library':
          'Añade tu propio elemento a la base de datos y la biblioteca',
      'Advanced Metrics': 'Métricas avanzadas',
      'Advanced profile tools': 'Herramientas avanzadas de perfil',
      'Anytime': 'En cualquier momento',
      'App Focus Mode': 'Modo de enfoque de la app',
      'Apple Watch can flow in cleanly through Apple Health. Garmin and COROS can feed the same dashboard too when they sync into Apple Health or Health Connect.':
          'El Apple Watch se integra sin problemas a través de Apple Health. Garmin y COROS también pueden alimentar el mismo panel si se sincronizan con Apple Health o Health Connect.',
      'Apply a real plan correction here instead of opening a deeper lane first.':
          'Aplica aquí una corrección real del plan en vez de abrir primero un nivel más profundo.',
      'Apply the coach decision directly to the next unfinished workout instead of only reading advice.':
          'Aplica la decisión del entrenador directamente al próximo entrenamiento sin terminar, en vez de solo leer el consejo.',
      'Athlete Academy': 'Academia del atleta',
      'Athlete Watchlist': 'Lista de seguimiento de atletas',
      'Athlete blueprint': 'Plano del atleta',
      'Athletics Campus': 'Campus de atletismo',
      'Athletics Leaderboard': 'Clasificación de atletismo',
      'Athletics Newsroom': 'Redacción de atletismo',
      'Athletics Watchlist': 'Lista de seguimiento de atletismo',
      'Automatically recalculated from your saved activities and current filters.':
          'Recalculado automáticamente a partir de tus actividades guardadas y los filtros actuales.',
      'Autopilot cues': 'Indicaciones del piloto automático',
      'Avg readiness': 'Preparación media',
      'BACK': 'ATRÁS',
      'BANISTER IMPULSE-RESPONSE MODEL': 'MODELO IMPULSO-RESPUESTA DE BANISTER',
      'BENEFITS & PHYSIOLOGY': 'BENEFICIOS & FISIOLOGÍA',
      'BIOENERGETICS MAP': 'MAPA BIOENERGÉTICO',
      'BOTA A': 'ZAPATILLA A',
      'BOTA B': 'BOTA B',
      'Back to world': 'Volver al mundo',
      'Barcode not found': 'Código de barras no encontrado',
      'Basic Information': 'Información básica',
      'Behavior goals': 'Objetivos de conducta',
      'Benchmark gaps': 'Brechas frente al benchmark',
      'Best next move': 'Mejor siguiente paso',
      'Block momentum': 'Impulso del bloque',
      'Block narrative': 'Narrativa del bloque',
      'Block roadmap': 'Hoja de ruta del bloque',
      'Bolest achilovky (Achilles Soreness)': 'Dolor en el tendón de Aquiles',
      'Bolest kolene (Knee Strain)': 'Dolor de rodilla',
      'Build your equipment locker': 'Monta tu taquilla de equipamiento',
      'Build your run and bike ladder':
          'Construye tu escalera de carrera y bici',
      'Build your\\nnutrition system': 'Crea tu\\nsistema de nutrición',
      'Built in RUNCYRA': 'Creado en RUNCYRA',
      'By accessing or using RUNCYRA ("the App"), you agree to be bound by these Terms of Service. If you do not agree to these terms, please do not use the App.':
          'Al acceder a RUNCYRA («la App») o usarla, aceptas quedar vinculado por estos Términos del servicio. Si no aceptas estos términos, no uses la App.',
      'CARBOHYDRATE ABSORPTION & OSMOLARITA':
          'ABSORCIÓN DE CARBOHIDRATOS & OSMOLARIDAD',
      'CARDIOVASCULAR DRIFT & AEROBIC EFFICIENCY':
          'DERIVA CARDIOVASCULAR & EFICIENCIA AERÓBICA',
      'Cardiovascular Drift (PW:HR)': 'Deriva cardiovascular (PW:HR)',
      'AEROBICALLY STABLE (EFFICIENT)': 'AERÓBICAMENTE ESTABLE (EFICIENTE)',
      'MILD CARDIOVASCULAR DRIFT': 'DERIVA CARDIOVASCULAR LEVE',
      'METABOLIC DECOUPLING (FATIGUE)': 'DESACOPLAMIENTO METABÓLICO (FATIGA)',
      'MEASURED HR DRIFT (BPM)': 'DERIVA DE FC MEDIDA (BPM)',
      'TEST HR DRIFT (BPM)': 'DERIVA DE FC DE PRUEBA (BPM)',
      'Reset to measured value': 'Restablecer al valor medido',
      'BLOOD PLASMA': 'PLASMA SANGUÍNEO',
      'GLYCOGEN RESERVE': 'RESERVA DE GLUCÓGENO',
      'CARDIAC STROKE VOLUME': 'VOLUMEN SISTÓLICO',
      '3D HEART CHAMBER & CARDIOMATRIX': 'CÁMARA CARDÍACA 3D & CARDIOMATRIZ',
      'Ventricular pulsation, systolic contraction & stress zones':
          'Pulsación ventricular, contracción sistólica y zonas de esfuerzo',
      'SHOW 3D': 'MOSTRAR 3D',
      'HIDE 3D': 'OCULTAR 3D',
      'Tactical Race Plan': 'Plan de carrera táctico',
      'AVERAGE PACE': 'RITMO MEDIO',
      'START RACE WITH THIS PACER': 'INICIAR CARRERA CON ESTE PACER',
      'ENERGY MATRIX & GLYCOGEN': 'MATRIZ DE ENERGÍA Y GLUCÓGENO',
      'WATCH THE WALL': 'CUIDADO CON EL MURO',
      'STABLE FUEL': 'COMBUSTIBLE ESTABLE',
      'Calories burned': 'Calorías quemadas',
      'Carbohydrates': 'Carbohidratos',
      'Hourly expenditure': 'Gasto por hora',
      'Fluid loss': 'Pérdida de líquidos',
      'Swipe finger across the graph to inspect route kilometers':
          'Desliza el dedo por el gráfico para inspeccionar los kilómetros de la ruta',
      'CHALLENGES': 'RETOS',
      'CHRONO-THERMAL CONTRAST': 'CONTRASTE CRONO-TÉRMICO',
      'Chronic Load & TSB': 'Carga crónica y TSB',
      'The ratio between long-term fitness (CTL), short-term fatigue (ATL) and form (TSB). Calculated from your logged workouts, not from an idealized model.':
          'La relación entre forma física a largo plazo (CTL), fatiga a corto plazo (ATL) y forma (TSB). Calculada a partir de tus entrenamientos registrados, no de un modelo teórico.',
      'Failed to load data': 'No se pudieron cargar los datos',
      'NOTHING TO MODEL YET': 'NADA QUE MODELAR TODAVÍA',
      'THE CURVE IS STILL ACCUMULATING': 'LA CURVA AÚN SE ESTÁ CARGANDO',
      'CTL (FITNESS) vs. ATL (FATIGUE) CURVES':
          'CURVAS CTL (FORMA) vs. ATL (FATIGA)',
      'PLANNED TOMORROW SESSION (TSS)': 'SESIÓN PLANIFICADA PARA MAÑANA (TSS)',
      'FITNESS (CTL)': 'FORMA FÍSICA (CTL)',
      'FATIGUE (ATL)': 'FATIGA (ATL)',
      'FORM (TSB BALANCE)': 'FORMA (BALANCE TSB)',
      'ACWR RATIO (GABBETT)': 'RATIO ACWR (GABBETT)',
      'CLAIM REWARD': 'RECLAMAR RECOMPENSA',
      'COACH NOTES': 'NOTAS DEL ENTRENADOR',
      'Calendar Overview': 'Resumen del calendario',
      'Camera': 'Cámara',
      'Campaign systems, district lore, vendor archives, museum records and live chronicle layers for the athletics campus.':
          'Sistemas de campaña, historia de los distritos, archivos de vendedores, registros del museo y capas de crónica en vivo para el campus de atletismo.',
      'Career Mode': 'Modo carrera',
      'Catch when synced physiology and lived reality stop telling the same story.':
          'Detecta cuándo la fisiología sincronizada y la realidad vivida dejan de contar la misma historia.',
      'Catch where the plan is drifting away from real proof.':
          'Detecta dónde el plan se aleja de la evidencia real.',
      'Change Photo': 'Cambiar foto',
      'Change route': 'Cambiar ruta',
      'Changes to Terms': 'Cambios en los términos',
      'Changes to This Policy': 'Cambios en esta política',
      'Checklist': 'Lista de comprobación',
      'Choose Photo Source': 'Elige la fuente de la foto',
      'Choose a Badge': 'Elige una Insignia',
      'Choose the cleanest way to add the next training signal so this screen keeps feeling like forward momentum.':
          'Elige la forma más limpia de añadir la siguiente señal de entrenamiento para que esta pantalla siga transmitiendo avance.',
      'Circadian Optimizer': 'Optimizador circadiano',
      'Clear all': 'Borrar todo',
      'Clear filters': 'Borrar filtros',
      'Clear this showcase slot': 'Vaciar esta ranura de la vitrina',
      'Closed athletics world': 'Mundo de atletismo cerrado',
      'Club Season': 'Temporada de club',
      'Club and community should feel like a real operating layer: who is carrying momentum, which team challenges are live, and what proof the group can point to right now.':
          'El club y la comunidad deben funcionar como una capa operativa real: quién tira del grupo, qué retos de equipo están activos y qué pruebas puede mostrar el grupo ahora mismo.',
      'Coach Consultation': 'Consulta con el entrenador',
      'Coach Week': 'Semana del entrenador',
      'Coach checkpoints': 'Puntos de control del entrenador',
      'Coach contradiction check': 'Comprobación de contradicciones del coach',
      'Coach debrief': 'Análisis del entrenador',
      'Coach decision digest': 'Resumen de decisiones del entrenador',
      'Coach horizon execution': 'Ejecución del horizonte del entrenador',
      'Coach lessons': 'Lecciones del entrenador',
      'Coach notes': 'Notas del entrenador',
      'Coach operating mode': 'Modo de trabajo del entrenador',
      'Coach precision is only as strong as the signals feeding it. This audit shows what the engine can trust and what is still blurring decisions.':
          'La precisión del entrenador solo es tan buena como las señales que la alimentan. Esta auditoría muestra en qué puede confiar el motor y qué sigue enturbiando las decisiones.',
      'Coach quick commands': 'Comandos rápidos del entrenador',
      'Coach shortcuts': 'Atajos del entrenador',
      'Coach signal': 'Señal del entrenador',
      'Coach snapshot': 'Resumen del entrenador',
      'Coach transparency': 'Transparencia del entrenador',
      'Coach trust summary': 'Resumen de confianza en el entrenador',
      'Coach week': 'Semana del coach',
      'Coach week outlook': 'Perspectiva semanal del entrenador',
      'Complete rest. Keep the day psychologically easy too.':
          'Descanso total. Mantén el día ligero también a nivel psicológico.',
      'Complete workouts to earn XP, then invest it in Game Mode.':
          'Completa entrenamientos para ganar XP y luego inviértelos en Game Mode.',
      'Complete your onboarding setup or pair Strava in settings to generate your daily plan.':
          'Completa la configuración inicial o vincula Strava en los ajustes para generar tu plan diario.',
      'Compliance forecast': 'Previsión de cumplimiento',
      'Confidence': 'Confianza',
      'Confidence Decay Radar': 'Radar de deterioro de la confianza',
      'Confidence pulse': 'Pulso de confianza',
      'Connect heart rate, pace, or power streams to unlock this view.':
          'Conecta los flujos de frecuencia cardíaca, ritmo o potencia para desbloquear esta vista.',
      'Connected data': 'Datos conectados',
      'Consistency economics': 'Economía de la constancia',
      'Consistency rescue': 'Rescate de la constancia',
      'Contact Us': 'Contáctanos',
      'Continue Season': 'Continuar temporada',
      'Contribute Work': 'Aportar trabajo',
      'Control tower': 'Torre de control',
      'Cost of aggression': 'Coste de la agresividad',
      'Create a new ladder and start tracking what unlocks each next tier.':
          'Crea una nueva escalera y empieza a seguir qué desbloquea cada nivel siguiente.',
      'Current coach horizon': 'Horizonte actual del entrenador',
      'Current tier progress': 'Progreso del nivel actual',
      'Cycle Command Center': 'Centro de mando del ciclo',
      'Cycle awareness should change the plan, not just the calendar.':
          'Conocer tu ciclo debería cambiar el plan, no solo el calendario.',
      'Cycle structure': 'Estructura del ciclo',
      'DAILY CORE': 'NÚCLEO DIARIO',
      'DECISION SUPPORT ENGINE': 'MOTOR DE APOYO A LA DECISIÓN',
      'DECOUPLING HR vs. PACE CURVE': 'DESACOPLE: CURVA FC vs. RITMO',
      'DECOUPLING INDEX (PW:HR)': 'ÍNDICE DE DESACOPLAMIENTO (PW:HR)',
      'DEMO': 'DEMO',
      'DNA Bio-Hacking Portal': 'Portal de biohacking de ADN',
      'DRIFT SINCE YESTERDAY': 'DERIVA DESDE AYER',
      'Daily Core': 'Base diaria',
      'Daily Duel': 'Duelo diario',
      'Daily Recovery Cockpit': 'Panel diario de recuperación',
      'Daily and weekly challenges should feel like a live mission board, not a passive checklist. This is where return pressure stays visible between meets.':
          'Los retos diarios y semanales deben sentirse como un tablero de misiones vivo, no como una lista pasiva. Aquí es donde la presión por volver sigue visible entre competiciones.',
      'Daily coach call': 'Decisión diaria del entrenador',
      'Daily protocols & timing': 'Protocolos diarios & timing',
      'Daily recovery cockpit': 'Panel diario de recuperación',
      'Data Storage and Security': 'Almacenamiento y seguridad de datos',
      'Data and Accuracy': 'Datos y precisión',
      'Data quality audit': 'Auditoría de calidad de datos',
      'Date': 'Fecha',
      'Day Planner': 'Planificador del día',
      'Day card sharing was dismissed.':
          'Se canceló el uso compartido de la tarjeta del día.',
      'Day mission': 'Misión del día',
      'Decide how much of the stack really needs to be rebuilt after a trigger fires.':
          'Decide cuánto de la estructura hay que reconstruir de verdad cuando salta un disparador.',
      'Decision Drift Guard': 'Guardián de deriva de decisiones',
      'Decision Replay': 'Repetición de la Decisión',
      'Decision debt': 'Deuda de decisiones',
      'Decision windows': 'Ventanas de decisión',
      'Default': 'Predeterminado',
      'Degraded Runtime Reached': 'Modo de ejecución degradado alcanzado',
      'Delete Record': 'Eliminar registro',
      'Delete Session': 'Eliminar sesión',
      'Description': 'Descripción',
      'Description of Service': 'Descripción del servicio',
      'Development Tracks': 'Vías de desarrollo',
      'Discard': 'Descartar',
      'Discard recording?': '¿Descartar la grabación?',
      'Disciplines': 'Disciplinas',
      'Distribution': 'Distribución',
      'Drag to simulate a training stress score (TSS) and see how it impacts your future fatigue and form.':
          'Arrastra para simular una carga de entrenamiento (TSS) y ver cómo afecta a tu fatiga y tu forma futuras.',
      'Durability watch': 'Vigilancia de durabilidad',
      'ELITE TIMING ARCHITECTURE': 'ARQUITECTURA DE TIMING DE ÉLITE',
      'ENTER RACE': 'ENTRAR EN LA CARRERA',
      'EVENT SCHEDULE': 'PROGRAMA DE COMPETICIÓN',
      'EXPORT TO REELS / STORIES': 'EXPORTAR A REELS / STORIES',
      'Each card should answer one question fast: is this venue worth another check, and why now?':
          'Cada tarjeta debe responder rápido a una sola pregunta: ¿merece la pena volver a mirar este lugar, y por qué ahora?',
      'Each phase has a job, and most wasted weeks come from drifting away from that job without noticing.':
          'Cada fase tiene una función, y la mayoría de las semanas desperdiciadas vienen de alejarte de ella sin darte cuenta.',
      'Edit Equipment': 'Editar equipamiento',
      'Edit Name': 'Editar nombre',
      'Educational content only. For medical conditions, eating disorders, or persistent symptoms (fatigue, injuries, GI issues), involve a qualified clinician or sports dietitian.':
          'Contenido solo educativo. Ante enfermedades, trastornos alimentarios o síntomas persistentes (fatiga, lesiones, problemas digestivos), consulta a un profesional sanitario o a un dietista deportivo cualificado.',
      'Elevation': 'Desnivel',
      'Elevation Profile': 'Perfil de elevación',
      'Enter Stadium': 'Entrar al estadio',
      'Enter the virtual world': 'Entra en el mundo virtual',
      'Enter world': 'Entrar al mundo',
      'Equipment Intelligence': 'Análisis del equipamiento',
      'Equipment Performance Hub': 'Centro de rendimiento del equipamiento',
      'Equipment intelligence is right below in this profile flow.':
          'El análisis del equipamiento está justo debajo en este perfil.',
      'Evening': 'Noche',
      'Event proximity pressure': 'Presión por la cercanía de la competición',
      'Event spotlight': 'Foco en la prueba',
      'Every category now includes scanning, database search, favorites, recent history, library quick-adds and full recipe creation.':
          'Cada categoría ahora incluye escaneo, búsqueda en la base de datos, favoritos, historial reciente, añadidos rápidos desde la biblioteca y creación completa de recetas.',
      'Every linked run and ride now feeds mileage directly into your shoes and bikes.':
          'Cada carrera y salida en bici vinculada suma ahora los kilómetros directamente a tus zapatillas y bicis.',
      'Evidence Sufficiency Gate': 'Umbral de suficiencia de evidencia',
      'Execution checkpoints': 'Puntos de control de ejecución',
      'Execution robustness': 'Robustez de la ejecución',
      'Execution simplicity': 'Simplicidad de ejecución',
      'Explore Network Map': 'Explorar el Mapa de Red',
      'Explore insights, game and labs by switching app modes below.':
          'Cambia los modos de la app abajo para explorar análisis, juego y laboratorios.',
      'Explore the interconnectivity of all 112+ modules, training logs, biological signals, and game elements in an interactive 2D orbital network.':
          'Explora la interconexión de los 112+ módulos, registros de entrenamiento, señales biológicas y elementos de juego en una red orbital 2D interactiva.',
      'Export the current coach horizon to calendar to unlock execution scoring, post-workout reviews, and debrief quality.':
          'Exporta el horizonte actual del entrenador al calendario para desbloquear la puntuación de ejecución, las revisiones post-entrenamiento y la calidad del debrief.',
      'FLOW SPECTROGRAM': 'ESPECTROGRAMA DE FLOW',
      'F_max (Sarcomere)': 'F_max (sarcómero)',
      'Failure mode radar': 'Radar de modos de fallo',
      'Fallback options': 'Opciones alternativas',
      'Fantasy board is full. Remove one ticket before adding another.':
          'El tablero de fantasy está lleno. Quita un ticket antes de añadir otro.',
      'Fetching nutrition data...': 'Obteniendo datos de nutrición...',
      'Filter lane': 'Barra de filtros',
      'First-week dashboard focus': 'Enfoque del panel en la primera semana',
      'Focus ladder': 'Escalera de foco',
      'Followed athletes should create quick reasons to return. This rail surfaces the strongest and freshest signals from the names you already care about.':
          'Los atletas que sigues deberían darte razones rápidas para volver. Este carrusel muestra las señales más fuertes y recientes de los nombres que ya te importan.',
      'Forge mission': 'Forjar misión',
      'Forged a new shared mission for this week.':
          'Se ha forjado una nueva misión compartida para esta semana.',
      'Free XP at a glance': 'XP gratis de un vistazo',
      'Freshness budget': 'Presupuesto de frescura',
      'Freshness is a resource. The coach should show where it needs to be protected and where it is most likely to leak away.':
          'La frescura es un recurso. El entrenador debe mostrar dónde protegerla y por dónde es más probable que se escape.',
      'Friction map': 'Mapa de fricción',
      'Fuel Command Brief': 'Informe de mando nutricional',
      'Fuel that explains performance, not just calories.':
          'Combustible que explica el rendimiento, no solo calorías.',
      'Fueling intervention': 'Intervención en la alimentación',
      'Functional Age': 'Edad funcional',
      'GAMEDAY PROTOCOL': 'PROTOCOLO DEL DÍA DE COMPETICIÓN',
      'GAP Slope Pacing': 'Ritmo GAP por Pendiente',
      '3D ELEVATION GAP PACE SIMULATOR':
          'SIMULADOR DE RITMO GAP DE ELEVACIÓN 3D',
      '3D ELEVATION PROFILE TRAJECTORY':
          'TRAYECTORIA DEL PERFIL DE ELEVACIÓN 3D',
      'GRADE AND PACE CONTROL': 'CONTROL DE PENDIENTE Y RITMO',
      'Incline / Decline (%)': 'Inclinación / Descenso (%)',
      'Target flat road pace': 'Ritmo objetivo en llano',
      'Equivalent GAP Pace': 'Ritmo GAP equivalente',
      'Pace after grade correction': 'Ritmo tras corrección de pendiente',
      'Metabolic Cost': 'Coste metabólico',
      'Relative to flat': 'En comparación con llano',
      'ELEVATION RUNNING AI GUIDE': 'GUÍA BIOMECÁNICA DE IA PARA CUESTAS',
      'GLITCH BOSS DETEKCE': 'DETECCIÓN DE GLITCH BOSS',
      'Gallery': 'Galería',
      'Game upgrades now show up alongside workouts and badges.':
          'Las mejoras del juego ahora aparecen junto a los entrenamientos y las insignias.',
      'Gear': 'Equipo',
      'Global Standings': 'Clasificación global',
      'Glucose command': 'Control de glucosa',
      'Goal pressure alignment': 'Alineación de la presión del objetivo',
      'Golden first reward': 'Primera recompensa dorada',
      'Google sign-in could not be completed.':
          'No se pudo completar el inicio de sesión con Google.',
      'Governing Law': 'Legislación aplicable',
      'Guardrails': 'Límites de seguridad',
      'Gut Training Protocol': 'Protocolo de entrenamiento intestinal',
      'HEAT': 'SERIE',
      'HRV Biofeedback Coach': 'Coach de Biofeedback HRV',
      'Healthspan-inspired estimate using the data currently available in the app, not a medical or vendor-authenticated age model.':
          'Estimación inspirada en el healthspan a partir de los datos disponibles ahora en la app, no un modelo de edad médico ni validado por un fabricante.',
      'Hours': 'Horas',
      'How We Use Your Information': 'Cómo Usamos Tu Información',
      'How the recovery score is being built from the health-store data today.':
          'Cómo se construye hoy la puntuación de recuperación a partir de los datos del almacén de salud.',
      'INSIGHTS & COACHING': 'ANÁLISIS & COACHING',
      'Identity, recovery, and performance are grouped here first so the profile reads like a dashboard instead of a long archive.':
          'Identidad, recuperación y rendimiento van agrupados aquí primero para que el perfil se lea como un panel y no como un archivo largo.',
      'If the day does not feel the way the plan expected, these are the next safest decisions.':
          'Si el día no va como el plan esperaba, estas son las decisiones más seguras a continuación.',
      'If you have any questions about these Terms of Service, please contact us through the app or email us at support@runcyra.com.':
          'Si tienes alguna pregunta sobre estos Términos de Servicio, contáctanos a través de la app o escríbenos a support@runcyra.com.',
      'If you have any questions about this Privacy Policy, please contact us through the app or email us at support@runcyra.com.':
          'Si tienes alguna pregunta sobre esta Política de privacidad, contáctanos a través de la app o escríbenos a support@runcyra.com.',
      'If-then rules': 'Reglas si-entonces',
      'Illness flag': 'Marca de enfermedad',
      'Impact Lab': 'Laboratorio de impacto',
      'Import Activities': 'Importar actividades',
      'Improve': 'Mejorar',
      'Information We Collect': 'Información que recopilamos',
      'Injury-sensitive mode': 'Modo sensible a lesiones',
      'Intake Recommendation': 'Recomendación de Ingesta',
      'Intellectual Property': 'Propiedad intelectual',
      'Intensity distribution': 'Distribución de la intensidad',
      'Intensity ladder': 'Escalera de intensidad',
      'Introduction': 'Introducción',
      'Keep': 'Conservar',
      'Keep Building': 'Seguir construyendo',
      'Key Concepts': 'Conceptos clave',
      'Key session map': 'Mapa de sesiones clave',
      'Know whether there is enough evidence to act, not just enough confidence to sound smart.':
          'Sabe si hay pruebas suficientes para actuar, no solo confianza suficiente para sonar inteligente.',
      'LANE': 'CALLE',
      'LEVEL UP': 'SUBIDA DE NIVEL',
      'LIVE HEATMAP': 'MAPA DE CALOR EN VIVO',
      'Lanes & Signals': 'Calles & señales',
      'Last updated: April 2026': 'Última actualización: abril de 2026',
      'Launch': 'Iniciar',
      'Launch Selected Zone': 'Iniciar la zona seleccionada',
      'Let proven wins tilt the next recommendation before theory does.':
          'Deja que las victorias probadas inclinen la siguiente recomendación antes que la teoría.',
      'Level A Supplement Library': 'Biblioteca de suplementos de nivel A',
      'Limitation of Liability': 'Limitación de responsabilidad',
      'Live Audio Coach': 'Entrenador de audio en vivo',
      'Live Campus Feed': 'Feed del campus en vivo',
      'Load Diagnostics': 'Diagnóstico de carga',
      'Load distribution': 'Distribución de la carga',
      'Load honesty': 'Honestidad de la carga',
      'Location permissions are denied.':
          'Los permisos de ubicación están denegados.',
      'Location permissions are permanently denied.':
          'Los permisos de ubicación están denegados permanentemente.',
      'Location services are disabled.':
          'Los servicios de ubicación están desactivados.',
      'Log': 'Registrar',
      'Log Activity': 'Registrar actividad',
      'Log what actually happened so the coach can judge execution quality and adapt the next week more intelligently.':
          'Registra lo que realmente pasó para que el entrenador pueda juzgar la calidad de la ejecución y ajustar la próxima semana con más criterio.',
      'Longest': 'Más larga',
      'MICROLEARNING': 'MICROAPRENDIZAJE',
      'MULTI-SOURCE SENSOR FUSION ENGINE':
          'MOTOR DE FUSIÓN DE SENSORES MULTIFUENTE',
      'Macro Balance': 'Balance de macros',
      'Main contributors': 'Factores principales',
      'Manual': 'Manual',
      'Map Conquest': 'Conquista del mapa',
      'Map conquest contribution': 'Contribución a la conquista del mapa',
      'Map conquest season': 'Temporada de conquista del mapa',
      'Map the exact events that should invalidate the current recommendation next.':
          'Define con precisión los eventos que deben invalidar la recomendación actual.',
      'Meet Calendar': 'Calendario de competiciones',
      'Meet Radar': 'Radar de Competiciones',
      'Meet Radar turns raw leaderboard rows into a quick venue briefing so the athletics tab feels alive, recent, and worth reopening.':
          'Meet Radar convierte las filas en bruto de la clasificación en un briefing rápido de la sede, para que la pestaña de atletismo se sienta viva, reciente y digna de volver a abrir.',
      'Micro-cycle verdict': 'Veredicto del microciclo',
      'Micronutrient Optimization': 'Optimización de micronutrientes',
      'Mileage, usage frequency, and sport split are calculated from your linked activities.':
          'El kilometraje, la frecuencia de uso y el reparto por deporte se calculan a partir de tus actividades vinculadas.',
      'Minimum effective week': 'Semana mínima efectiva',
      'Minutes': 'Minutos',
      'Mission Board': 'Tablón de misiones',
      'Mission Pressure': 'Presión de la misión',
      'Momentum board': 'Panel de momentum',
      'Morning': 'Mañana',
      'Multiplayer Readiness': 'Preparación para Multijugador',
      'News Watchlist': 'Lista de seguimiento de noticias',
      'Next best actions': 'Siguientes mejores acciones',
      'Next check': 'Próxima comprobación',
      'Next move': 'Próximo paso',
      'Nic': 'Nic',
      'No Free XP claim yet today. Your first reward will appear here as a glowing bar and in the feed below.':
          'Hoy todavía no has reclamado XP gratis. Tu primera recompensa aparecerá aquí como una barra brillante y en el feed de abajo.',
      'No activities yet.': 'Todavía no hay actividades.',
      'No activity stream available yet':
          'Aún no hay flujo de actividad disponible',
      'No articles match the current filters.':
          'Ningún artículo coincide con los filtros actuales.',
      'No data found for these filters.':
          'No se han encontrado datos para estos filtros.',
      'No equipment': 'Sin equipamiento',
      'No fantasy tickets drafted yet. Start with one leader and one watchlist-backed athlete so the board has both safety and tension.':
          'Aún no has creado ningún ticket de fantasy. Empieza con un líder y un atleta de tu lista de seguimiento para que el panel tenga seguridad y tensión.',
      'No hard work planned today. Keep movement easy and let recovery do the real work.':
          'Hoy no hay trabajo duro en el plan. Mantén el movimiento suave y deja que la recuperación haga el trabajo de verdad.',
      'No linked activities yet. Once you select this equipment in workouts, kilometers will start accumulating here automatically.':
          'Aún no hay actividades vinculadas. En cuanto selecciones este equipo en los entrenamientos, los kilómetros empezarán a acumularse aquí automáticamente.',
      'No live leaderboard payload yet':
          'Aún no hay datos en vivo de la clasificación',
      'No meets matching filters found.':
          'No se encontraron competiciones que coincidan con los filtros.',
      'No multiplayer rows yet': 'Aún no hay registros de multijugador',
      'No result yet': 'Aún sin resultado',
      'No rivals yet — complete your first meet.':
          'Aún no hay rivales — completa tu primera competición.',
      'No route found in the imported file':
          'No se encontró ninguna ruta en el archivo importado',
      'No saved watchlist yet': 'Aún no hay lista de seguimiento guardada',
      'No sessions': 'Sin sesiones',
      'No supplements logged for today': 'Hoy no hay suplementos registrados',
      'No upcoming planned workout is available to update.':
          'No hay ningún entrenamiento planificado próximo que actualizar.',
      'No zone data available': 'No hay datos de zonas disponibles',
      'Not enough valid running data yet':
          'Aún no hay suficientes datos de carrera válidos',
      'Numbers to Remember': 'Cifras que debes recordar',
      'Nutrition Command Center': 'Panel de nutrición',
      'Nutrition Dashboard': 'Panel de nutrición',
      'Nutrition Tools': 'Herramientas de nutrición',
      'Calculators, meal targets, and nutrition insights':
          'Calculadoras, objetivos de comidas y datos nutricionales',
      'Performance Nutrition Guide': 'Guía de nutrición deportiva',
      'Performance Dark Theme': 'Tema oscuro de rendimiento',
      'Standard Dark Theme': 'Tema oscuro estándar',
      'Daily Fueling & Hydration': 'Nutrición e hidratación diaria',
      'Glucose & Glycemic Response': 'Glucosa y respuesta glucémica',
      'Glycemic Response & Stability': 'Respuesta y estabilidad glucémica',
      'Nutrition saved and added to Library!':
          '¡Nutrición guardada y añadida a la Biblioteca!',
      'Obnovit': 'Actualizar',
      'Official first': 'Oficiales primero',
      'One enclosed campus with a visible outer ring, active interior zones and seamless transitions.':
          'Un campus cerrado con un anillo exterior visible, zonas interiores activas y transiciones sin cortes.',
      'One month view for training, streak continuity, and support signals in the same rhythm.':
          'Una vista de un mes para el entrenamiento, la continuidad de la racha y las señales de apoyo en el mismo ritmo.',
      'Open Athletics': 'Abrir atletismo',
      'Open Event Hub': 'Abrir el centro de eventos',
      'Open Game': 'Abrir juego',
      'Open Info': 'Abrir info',
      'Open Lab': 'Abrir el laboratorio',
      'Open Meet Radar': 'Abrir el radar de competiciones',
      'Open Newsroom': 'Abrir newsroom',
      'Open Rivals': 'Abrir rivales',
      'Open academy': 'Abrir academia',
      'Open action window': 'Abrir ventana de acción',
      'Open adaptive alert routing':
          'Abrir el enrutamiento adaptativo de alertas',
      'Open adaptive alerts': 'Abrir alertas adaptativas',
      'Open adaptive setup': 'Abrir configuración adaptativa',
      'Open add meal': 'Abrir añadir comida',
      'Open athlete': 'Abrir atleta',
      'Open athletics': 'Abrir atletismo',
      'Open autopilot day': 'Abrir día en piloto automático',
      'Open barcode': 'Abrir código de barras',
      'Open calendar': 'Abrir el calendario',
      'Open challenge forge': 'Abrir la forja de desafíos',
      'Open challenges': 'Abrir retos',
      'Open coach ops': 'Abrir operaciones del entrenador',
      'Open coach week': 'Abrir semana de entrenador',
      'Open commerce command': 'Abrir el centro de comercio',
      'Open completion loop': 'Abrir el bucle de finalización',
      'Open confidence decay radar': 'Abrir el radar de pérdida de confianza',
      'Open confidence envelope': 'Abrir banda de confianza',
      'Open confidence preservation': 'Abrir preservación de la confianza',
      'Open confidence recovery ETA': 'Abrir ETA de recuperación de confianza',
      'Open conquest map': 'Abrir el mapa de conquista',
      'Open cookbook': 'Abrir recetario',
      'Open counterfactual coach': 'Abrir entrenador contrafactual',
      'Open creator mode': 'Abrir el modo creador',
      'Open data truth': 'Abrir la verdad de los datos',
      'Open day planner': 'Abrir el planificador del día',
      'Open decision drift guard': 'Abrir el guardián de deriva de decisiones',
      'Open decision replay': 'Abrir repetición de decisiones',
      'Open decision validity horizon':
          'Abrir el horizonte de validez de la decisión',
      'Open evidence sufficiency': 'Abrir la suficiencia de evidencia',
      'Open execution dose': 'Abrir la dosis de ejecución',
      'Open experiment sprint': 'Abrir sprint de experimentos',
      'Open fallback mode': 'Abrir modo de reserva',
      'Open fantasy': 'Abrir fantasy',
      'Open full readout': 'Abrir el informe completo',
      'Open game': 'Abrir juego',
      'Open game world': 'Abrir mundo de juego',
      'Open health vault': 'Abrir la bóveda de salud',
      'Open intake calculator': 'Abrir la calculadora de ingesta',
      'Open intervention impact': 'Abrir el impacto de las intervenciones',
      'Open intervention memory': 'Abrir la memoria de intervenciones',
      'Open intervention queue': 'Abrir cola de intervenciones',
      'Open journey': 'Abrir el recorrido',
      'Open leaderboard': 'Abrir la clasificación',
      'Open module': 'Abrir módulo',
      'Open news watchlist': 'Abrir lista de seguimiento de noticias',
      'Open newsroom': 'Abrir la redacción',
      'Open nutrition log': 'Abrir el registro de nutrición',
      'Open nutrition tips': 'Abrir consejos de nutrición',
      'Open outcome timeline': 'Abrir línea temporal de resultados',
      'Open payback planner': 'Abrir planificador de recuperación',
      'Open plan acknowledgment': 'Abrir la confirmación del plan',
      'Open pressure relief proof': 'Abrir la prueba de alivio de presión',
      'Open recommendation weighting':
          'Abrir la ponderación de recomendaciones',
      'Open recovery budget': 'Abrir el presupuesto de recuperación',
      'Open recovery debt ledger': 'Abrir libro de deuda de recuperación',
      'Open recovery delta proof': 'Abrir la prueba del delta de recuperación',
      'Open replay': 'Abrir la repetición',
      'Open resource vault': 'Abrir la bóveda de recursos',
      'Open revalidation ROI': 'Abrir ROI de revalidación',
      'Open revalidation cascade': 'Abrir la cascada de revalidación',
      'Open revalidation deferral': 'Abrir el aplazamiento de revalidación',
      'Open revalidation opportunity cost':
          'Abrir el coste de oportunidad de la revalidación',
      'Open revalidation payload': 'Abrir payload de revalidación',
      'Open revalidation regret': 'Abrir arrepentimiento de revalidación',
      'Open revalidation trigger map':
          'Abrir el mapa de disparadores de revalidación',
      'Open review inbox': 'Abrir la bandeja de revisión',
      'Open rivals': 'Abrir rivales',
      'Open rule engine': 'Abrir el motor de reglas',
      'Open saved watchlist': 'Abrir lista de seguimiento guardada',
      'Open season journey': 'Abrir el recorrido de la temporada',
      'Open share cards': 'Abrir las tarjetas para compartir',
      'Open shop': 'Abrir la tienda',
      'Open signal acquisition': 'Abrir adquisición de señal',
      'Open signal conflict resolver':
          'Abrir el resolutor de conflictos de señales',
      'Open social hub': 'Abrir el hub social',
      'Open story': 'Abrir la historia',
      'Open strain spend map': 'Abrir mapa de gasto de carga',
      'Open streak board': 'Abrir tablero de rachas',
      'Open stress cost allocator': 'Abrir el asignador de coste de estrés',
      'Open team mode': 'Abrir el modo equipo',
      'Open the full Performance Lab':
          'Abrir el Laboratorio de rendimiento completo',
      'Open the right action first so this section feels like momentum, not just archived effort.':
          'Abre primero la acción correcta para que esta sección se sienta como impulso y no como esfuerzo archivado.',
      'Open training': 'Abrir entrenamiento',
      'Open trust arbitration': 'Abrir el arbitraje de confianza',
      'Open watchlist': 'Abrir la lista de seguimiento',
      'Open weekly autopilot': 'Abrir el autopiloto semanal',
      'Outdoor': 'Aire libre',
      'Outdoor sessions should visibly move the season map, not disappear after upload.':
          'Las sesiones al aire libre deberían mover visiblemente el mapa de temporada, no desaparecer tras subirlas.',
      'Overlay Studio': 'Estudio de overlays',
      'PERFORMANCE FOCUS': 'ENFOQUE DE RENDIMIENTO',
      'PERFORMANCE NUTRITION EDUCATION': 'FORMACIÓN EN NUTRICIÓN DEPORTIVA',
      'PHASE GOAL': 'OBJETIVO DE FASE',
      'POKLADNA FRAKCE': 'TESORERÍA DE LA FACCIÓN',
      'PREMIUM REWARD LOUNGE': 'SALÓN DE RECOMPENSAS PREMIUM',
      'Pain flag': 'Marcador de dolor',
      'Payback Planner': 'Planificador de compensación',
      'Pennation angle': 'Ángulo de pennación',
      'People you follow stay visible here, so the athletics tab becomes personal instead of generic.':
          'Las personas a las que sigues siguen visibles aquí, así la pestaña de atletismo se vuelve personal en lugar de genérica.',
      'Performance Card': 'Tarjeta de rendimiento',
      'Performance Chart': 'Gráfico de Rendimiento',
      'Performance Ladder': 'Escalera de rendimiento',
      'Periodization Module': 'Módulo de periodización',
      'Personal Records': 'Récords personales',
      'Phase exit criteria': 'Criterios de salida de la fase',
      'Phase fit': 'Ajuste a la fase',
      'Phase guardrails': 'Límites de la fase',
      'Physiological CSA': 'CSA fisiológica',
      'Pick the runner model that appears in the campus and in every race.':
          'Elige el modelo de corredor que aparece en el campus y en cada carrera.',
      'Plan stability': 'Estabilidad del plan',
      'Point camera at the barcode': 'Apunta la cámara al código de barras',
      'Pojmenuj build': 'Nombra el build',
      'Post-session readout': 'Lectura posterior a la sesión',
      'Premium academy progression hub':
          'Centro premium de progresión de la academia',
      'Price the cost of waiting too long versus refreshing too early.':
          'Calcula lo que cuesta esperar demasiado frente a actualizar demasiado pronto.',
      'Priority race': 'Carrera prioritaria',
      'Priority stack': 'Pila de prioridades',
      'Pro coach roadmap': 'Hoja de ruta del coach Pro',
      'Profile Overview': 'Resumen del perfil',
      'Profile focus rail': 'Barra de enfoque del perfil',
      'Progress': 'Progreso',
      'Progress snapshot': 'Instantánea del progreso',
      'Progression timeline': 'Cronología de progresión',
      'Prove what actually works instead of collecting infinite advice.':
          'Demuestra qué funciona de verdad en vez de acumular consejos infinitos.',
      'Quick Actions': 'Acciones rápidas',
      'Quick Zone Access': 'Acceso Rápido a Zonas',
      'Quick symptom logging': 'Registro rápido de síntomas',
      'Quick take': 'Resumen rápido',
      'Quick-add amount updated in Library.':
          'Cantidad de añadido rápido actualizada en la Biblioteca.',
      'RAW GENOTYPE FILE SECURE VAULT':
          'BÓVEDA SEGURA DEL ARCHIVO DE GENOTIPO EN BRUTO',
      'READINESS': 'PREPARACIÓN',
      'RECOMMENDED NEXT STEP': 'SIGUIENTE PASO RECOMENDADO',
      'RECOMMENDED WORKOUTS': 'ENTRENAMIENTOS RECOMENDADOS',
      'RESET': 'REINICIAR',
      'RIVAL': 'RIVAL',
      'RIVALS & RANKINGS': 'RIVALES & CLASIFICACIONES',
      'RUNCYRA ("we", "our", or "us") is committed to protecting your privacy. This Privacy Policy explains how we collect, use, disclose, and safeguard your information when you use our endurance fitness application.':
          'RUNCYRA ("nosotros", "nuestro" o "nos") se compromete a proteger tu privacidad. Esta Política de Privacidad explica cómo recopilamos, usamos, divulgamos y protegemos tu información cuando usas nuestra aplicación de fitness de resistencia.',
      'RUNCYRA is an endurance fitness tracking application that allows users to log training activities, track performance metrics, analyze workouts, and sync data with third-party services like Strava.':
          'RUNCYRA es una aplicación de seguimiento de fitness de resistencia que permite a los usuarios registrar actividades de entrenamiento, seguir métricas de rendimiento, analizar sesiones y sincronizar datos con servicios de terceros como Strava.',
      'Race execution confidence': 'Confianza en la ejecución de la carrera',
      'Race readiness': 'Preparación para la carrera',
      'Race runway': 'Aproximación a la carrera',
      'Race strategy': 'Estrategia de carrera',
      'Race this event to enter the ladder.':
          'Compite en esta prueba para entrar en el ranking.',
      'Rank Tiers': 'Niveles de rango',
      'Rankings are estimated from your personal bests against World Athletics reference times. Wind-assisted marks do not count.':
          'La clasificación se estima a partir de tus mejores marcas personales frente a los tiempos de referencia de World Athletics. Las marcas con viento a favor no cuentan.',
      'Readiness Breakdown': 'Desglose de la preparación',
      'Readiness check-in': 'Check-in de preparación',
      'Readiness decay risk': 'Riesgo de caída de la preparación',
      'Readiness windows': 'Ventanas de preparación',
      'Real World Bridge': 'Puente al mundo real',
      'Recent XP Activity': 'Actividad XP reciente',
      'Recipe ingredients': 'Ingredientes de la receta',
      'Recommendation Weighting': 'Ponderación de recomendaciones',
      'Recommended Stacks': 'Stacks Recomendados',
      'Record Activity': 'Registrar actividad',
      'Recovery Alerts': 'Alertas de recuperación',
      'Recovery Debt Ledger': 'Libro de Deuda de Recuperación',
      'Recovery Delta Proof': 'Prueba del delta de recuperación',
      'Recovery confidence': 'Confianza en la recuperación',
      'Recovery contour': 'Contorno de recuperación',
      'Recovery ladder': 'Escalera de recuperación',
      'Recovery protocol': 'Protocolo de recuperación',
      'Rekordy': 'Récords',
      'Remove Badge': 'Quitar la insignia',
      'Remove Default': 'Quitar predeterminado',
      'Remove route': 'Eliminar ruta',
      'Replan confidence': 'Confianza en la replanificación',
      'Replan watch': 'Vigilancia de replanificación',
      'Replay the choices, not just the score.':
          'Repite las decisiones, no solo el resultado.',
      'Resource allocation': 'Asignación de recursos',
      'Rest or very light movement. Keep the day clean and let freshness come back.':
          'Descanso o movimiento muy suave. Mantén el día limpio y deja que vuelva la frescura.',
      'Restore strong data with the smallest next steps that matter most.':
          'Recupera datos sólidos con los siguientes pasos más pequeños que más importan.',
      'Retire': 'Retirar',
      'Retire Equipment': 'Retirar equipamiento',
      'Retry': 'Reintentar',
      'Retry Connection': 'Reintentar conexión',
      'Return Path': 'Ruta de vuelta',
      'Revalidation Opportunity Cost':
          'Coste de oportunidad de la revalidación',
      'Revalidation Payload': 'Carga de revalidación',
      'Revalidation Trigger Map': 'Mapa de disparadores de revalidación',
      'Reward Station': 'Estación de recompensas',
      'Reward history': 'Historial de recompensas',
      'Reward ladder progress': 'Progreso en la escalera de recompensas',
      'Rewarded AdMob ads give bonus XP and help keep the game alive. First watch is 50 XP, then five more are 10 XP each.':
          'Los anuncios recompensados de AdMob te dan XP extra y ayudan a mantener vivo el juego. El primero da 50 XP, y los cinco siguientes 10 XP cada uno.',
      'Risk alerts': 'Alertas de riesgo',
      'Rival Chase': 'Caza al rival',
      'Rival Pressure': 'Presión de los rivales',
      'Rival Pulse': 'Pulso de rivales',
      'Route': 'Ruta',
      'Route imported successfully': 'Ruta importada correctamente',
      'Route overlay': 'Superposición de la ruta',
      'Runner identity': 'Identidad como corredor',
      'SCREEN TIME': 'TIEMPO DE PANTALLA',
      'SEBRAT': 'RECOGER',
      'SELECT DISCIPLINE': 'ELIGE DISCIPLINA',
      'SITEMAP & BIO-NETWORK': 'MAPA DEL SITIO & BIO-RED',
      'SOVEREIGN BREATH COACH': 'COACH DE RESPIRACIÓN SOBERANO',
      'START LIST': 'LISTA DE SALIDA',
      'STREAK MULTIPLIER': 'MULTIPLICADOR DE RACHA',
      'Safe world mode is active so the game can run without crashing while the heavy world renderer is isolated.':
          'El modo de mundo seguro está activo para que el juego funcione sin fallos mientras el renderizador pesado del mundo está aislado.',
      'Satellite': 'Satélite',
      'Satellite Trails': 'Estelas de satélite',
      'Save Changes': 'Guardar cambios',
      'Save Training Session': 'Guardar sesión de entrenamiento',
      'Edit Training Session': 'Editar sesión de entrenamiento',
      'Add Training Session': 'Añadir sesión de entrenamiento',
      'Please enter distance': 'Introduce la distancia',
      'Please enter a valid distance': 'Introduce una distancia válida',
      'Please enter duration': 'Introduce la duración',
      'Save check-in': 'Guardar check-in',
      'Save quick add': 'Guardar el añadido rápido',
      'Save recipe': 'Guardar receta',
      'Save review': 'Guardar la valoración',
      'Save to Personal Library': 'Guardar en la biblioteca personal',
      'Saved stories become more valuable when they are treated like a return path with editorial intent, not a list you forget after tapping bookmark.':
          'Las historias guardadas ganan valor cuando las tratas como un camino de vuelta con intención editorial y no como una lista que olvidas justo después de tocar el marcador.',
      'Scan Food Barcode': 'Escanear código de barras del alimento',
      'Science-Based Targets': 'Objetivos basados en la ciencia',
      'Seamlessly transition to active virtual zones':
          'Pasa sin interrupciones a las zonas virtuales activas',
      'Season Journey': 'Viaje de temporada',
      'Season Objectives': 'Objetivos de temporada',
      'Season context': 'Contexto de temporada',
      'Season roadmap': 'Hoja de ruta de la temporada',
      'Season spotlight': 'Foco de la temporada',
      'Select Duration': 'Selecciona la duración',
      'Select a coach persona to guide you via real-time commentary.':
          'Elige una personalidad de entrenador que te guíe con comentarios en tiempo real.',
      'Select activities to import': 'Selecciona las actividades a importar',
      'Selected splits': 'Parciales seleccionados',
      'Server Contract Ready': 'Contrato del servidor listo',
      'Serving Definition': 'Definición de Ración',
      'Session Focus': 'Foco de la sesión',
      'Session cost map': 'Mapa de coste de las sesiones',
      'Set as Default': 'Establecer como Predeterminado',
      'Share a clean spotlight card so athletics feels like a story worth passing on, not only browsing.':
          'Comparte una tarjeta destacada limpia para que el atletismo se sienta como una historia digna de compartir, no solo de ojear.',
      'Share the daily snapshot as a compact athlete update.':
          'Comparte el resumen diario como una actualización compacta del atleta.',
      'Shareable athlete cards': 'Tarjetas de atleta compartibles',
      'Short signals worth your attention before you compare longer trends.':
          'Señales cortas que merecen tu atención antes de comparar tendencias más largas.',
      'Short-term heat, training consistency and academy output in one cleaner block.':
          'Intensidad a corto plazo, constancia en el entrenamiento y rendimiento de la academia en un bloque más limpio.',
      'Show the body change only where synced evidence can back it.':
          'Muestra el cambio corporal solo donde los datos sincronizados puedan respaldarlo.',
      'Show the cost of waiting before weak confidence silently compounds.':
          'Muestra el coste de esperar antes de que la confianza débil se acumule en silencio.',
      'Showcase Badges': 'Insignias destacadas',
      'Signal Acquisition Planner': 'Planificador de captación de señales',
      'Signal Conflict Resolver': 'Resolución de conflictos de señales',
      'Signal blind spots': 'Puntos ciegos de la señal',
      'Signals to carry forward': 'Señales que llevarte contigo',
      'Simple Mode Active': 'Modo simple activo',
      'Simulate Tomorrow\\\'s Workout': 'Simular el Entrenamiento de Mañana',
      'Sledovat reklamu (+3 starty)': 'Ver anuncio (+3 salidas)',
      'Sleep Need': 'Necesidad de sueño',
      'Sleep Timing Coach': 'Coach de horarios de sueño',
      'Smart Insole Telemetry': 'Telemetría de plantilla inteligente',
      'Smart Scaling': 'Escalado inteligente',
      'Social Hub': 'Centro social',
      'Sources': 'Fuentes',
      'Split cues': 'Avisos de parciales',
      'Splits': 'Parciales',
      'Spotlight Leader': 'Líder destacado',
      'Stadium, lab and shop are all inside one interactive academy campus.':
          'El estadio, el laboratorio y la tienda están todos dentro de un mismo campus interactivo de la academia.',
      'Start Race': 'Iniciar carrera',
      'Start Recording': 'Iniciar grabación',
      'Start saving stories in the newsroom so this becomes a genuine return path instead of a one-pass feed.':
          'Empieza a guardar historias en la sala de redacción para que esto se convierta en un sitio al que vuelves de verdad y no en un feed de un solo vistazo.',
      'Stimulus coverage': 'Cobertura de estímulos',
      'Storyline Radar': 'Radar de historias',
      'Strain Target': 'Objetivo de esfuerzo',
      'Strategic patience': 'Paciencia estratégica',
      'Streaks with meaning': 'Rachas con sentido',
      'Stress balance': 'Balance de carga',
      'Strict low-fiber, high carb sequence (10g/kg BW) to saturate muscle glycogen stores.':
          'Secuencia estricta baja en fibra y alta en carbohidratos (10g/kg BW) para saturar los depósitos de glucógeno muscular.',
      'Styl mapy': 'Estilo de mapa',
      'Success markers': 'Indicadores de éxito',
      'Supplement Routine': 'Rutina de suplementos',
      'Support bottleneck': 'Cuello de botella del soporte',
      'Support pressure': 'Presión del apoyo',
      'Synced 10.0 km & 150m elevation to club.':
          '10.0 km & 150m de desnivel sincronizados con el club.',
      'TOP LISTS': 'MEJORES MARCAS',
      'TRAINING': 'ENTRENAMIENTO',
      'TRAINING STORY': 'HISTORIA DEL ENTRENAMIENTO',
      'Tap + to log your first training':
          'Toca + para registrar tu primer entrenamiento',
      'Tap a module for a practical deep dive (key concepts, numbers to remember, and action steps).':
          'Toca un módulo para un análisis práctico a fondo (conceptos clave, cifras que recordar y pasos a seguir).',
      'Tap any day to open nutrition + training together':
          'Toca cualquier día para abrir nutrición + entrenamiento juntos',
      'Tap the chart to inspect each point.':
          'Toca el gráfico para inspeccionar cada punto.',
      'Taper shield': 'Escudo del tapering',
      'Target goals updated!': '¡Objetivos actualizados!',
      'Team Mode': 'Modo equipo',
      'Termination': 'Terminación',
      'Terrain': 'Terreno',
      'Thanks for the support': 'Gracias por el apoyo',
      'The App and its original content, features, and functionality are owned by RUNCYRA and are protected by international copyright, trademark, and other intellectual property laws. You retain ownership of any data you submit to the App.':
          'La App y su contenido original, sus funciones y su funcionalidad son propiedad de RUNCYRA y están protegidos por las leyes internacionales de derechos de autor, marcas y otras leyes de propiedad intelectual. Conservas la propiedad de cualquier dato que envíes a la App.',
      'The App may integrate with third-party services like Strava. Your use of these services is subject to their respective terms and privacy policies. We are not responsible for the content, practices, or availability of any third-party services.':
          'La App puede integrarse con servicios de terceros como Strava. Tu uso de esos servicios está sujeto a sus respectivos términos y políticas de privacidad. No nos hacemos responsables del contenido, las prácticas ni la disponibilidad de ningún servicio de terceros.',
      'The App provides fitness tracking and analytics tools. While we strive to ensure data accuracy, we cannot guarantee the precision of all measurements (heart rate, pace, distance, elevation, etc.). Use the data as a reference tool, not as medical or professional advice.\\n\\nConsult with qualified professionals for training programs, health assessments, or any medical concerns.':
          'La App ofrece herramientas de seguimiento de fitness y análisis. Aunque nos esforzamos por garantizar la exactitud de los datos, no podemos garantizar la precisión de todas las mediciones (frecuencia cardiaca, ritmo, distancia, desnivel, etc.). Usa los datos como referencia, no como consejo médico o profesional.\\n\\nConsulta con profesionales cualificados para programas de entrenamiento, evaluaciones de salud o cualquier duda médica.',
      'The academy should feel like a season story, not a disconnected collection of stats.':
          'La academia debería sentirse como la historia de una temporada, no como una colección inconexa de estadísticas.',
      'The app and backend now agree on a leaderboard snapshot shape with `top200`, `aroundUser`, `currentUser`, live status and cut line metadata. Once the server starts sending real data, this screen will switch over without fake placeholders.':
          'La app y el backend ya coinciden en la forma del snapshot de la clasificación con `top200`, `aroundUser`, `currentUser`, estado en vivo y metadatos de la línea de corte. En cuanto el servidor empiece a enviar datos reales, esta pantalla cambiará sin marcadores falsos.',
      'The biggest drivers versus the previous meaningful synced day.':
          'Los mayores factores frente al último día sincronizado con datos relevantes.',
      'The coach should make it obvious what matters most right now instead of treating every recommendation as equally urgent.':
          'El entrenador debe dejar claro qué es lo más importante ahora mismo, en lugar de tratar cada recomendación como igual de urgente.',
      'The coach should show what it knows, what it is inferring, and what would make the decision sharper.':
          'El entrenador debería mostrar qué sabe, qué está infiriendo y qué haría más precisa la decisión.',
      'The combination of your cumulative recovery budget and training maturity indicates that focusing on consistency today yields the greatest long-term endurance adaptation.':
          'La combinación de tu presupuesto acumulado de recuperación y tu madurez de entrenamiento indica que centrarte hoy en la constancia produce la mayor adaptación de resistencia a largo plazo.',
      'The current activity will be lost and not saved to training log.':
          'La actividad actual se perderá y no se guardará en el registro de entrenamiento.',
      'The dashboard is connected, but it still needs a few usable Apple Health samples before today can be scored well.':
          'El panel está conectado, pero aún necesita algunas muestras utilizables de Apple Health para poder puntuar bien el día de hoy.',
      'The fastest reason to come back tomorrow is a rival who is still just ahead of you.':
          'La razón más rápida para volver mañana es un rival que sigue justo por delante de ti.',
      'The game becomes stickier when today\\\'s season objectives are explicit instead of hidden inside scattered numbers.':
          'El juego engancha más cuando los objetivos de temporada de hoy son explícitos en lugar de estar escondidos entre números dispersos.',
      'The most common fuel actions should be one tap away, not hidden behind scrolling and category choices.':
          'Las acciones de nutrición más habituales deberían estar a un toque, no escondidas tras scroll y menús de categorías.',
      'The point of this board is not generic sharing. It gives the athlete a short list of outputs that already have narrative tension, useful proof, and a next move.':
          'El sentido de este tablero no es compartir por compartir. Le da al atleta una lista corta de resultados que ya tienen tensión narrativa, pruebas útiles y un siguiente paso.',
      'The profile should introduce the athlete system in four simple lanes before exposing the full archive.':
          'El perfil debería presentar el sistema del atleta en cuatro calles sencillas antes de mostrar el archivo completo.',
      'The watchlist should show the strongest and freshest signals from the names you already care about, not ask you to rediscover them in the full rankings every time.':
          'La lista de seguimiento debe mostrar las señales más fuertes y recientes de los nombres que ya te importan, en vez de obligarte a redescubrirlos cada vez en la clasificación completa.',
      'These Terms shall be governed by and construed in accordance with applicable laws, without regard to its conflict of law provisions.':
          'Estos Términos se regirán e interpretarán de conformidad con la legislación aplicable, sin atender a sus disposiciones sobre conflicto de leyes.',
      'These are simple default rules the athlete can follow without negotiating every situation from scratch.':
          'Estas son reglas por defecto simples que el atleta puede seguir sin negociar cada situación desde cero.',
      'These are the highest-leverage inputs to improve coach accuracy next, not just more data for the sake of data.':
          'Estas son las entradas con mayor impacto para mejorar la precisión del entrenador, no solo más datos por tener datos.',
      'These are the highest-value next moves right now, not the longest possible to-do list.':
          'Estos son los siguientes pasos de mayor valor ahora mismo, no la lista de tareas más larga posible.',
      'These are the missing anchors that still limit how precise the coach can be about performance and progression.':
          'Estos son los anclajes que faltan y que aún limitan la precisión del entrenador sobre el rendimiento y la progresión.',
      'These are the moments in the week where small decisions have outsized consequences.':
          'Estos son los momentos de la semana en los que las decisiones pequeñas tienen consecuencias desproporcionadas.',
      'These are the next places where the coach sees real upside, without pretending every improvement has to come from adding more training.':
          'Estos son los siguientes puntos donde el entrenador ve una mejora real, sin fingir que todo progreso tiene que venir de entrenar más.',
      'These are the places where the coach still does not see clearly enough and has to infer more than ideal.':
          'Estos son los puntos donde el coach todavía no ve con suficiente claridad y tiene que deducir más de lo ideal.',
      'These are the places where the week is most likely to lose value inside real life, not just inside the training theory.':
          'Estos son los puntos donde la semana pierde valor con más probabilidad en la vida real, no solo en la teoría del entrenamiento.',
      'These are the sessions or decision points carrying the biggest cost in the week, so the user knows what deserves protection.':
          'Estas son las sesiones o los puntos de decisión con el mayor coste de la semana, para que el usuario sepa qué merece protección.',
      'These are the sessions that actually carry the week. Everything else should support them instead of competing with them.':
          'Estas son las sesiones que de verdad sostienen la semana. Todo lo demás debe apoyarlas en lugar de competir con ellas.',
      'These are the signs that the week is actually working, plus the traps that usually make it look productive while leaking value.':
          'Estas son las señales de que la semana realmente funciona, más las trampas que la hacen parecer productiva mientras pierde valor.',
      'These are the small repeated actions that make the plan more likely to work in real life.':
          'Estas son las pequeñas acciones repetidas que hacen que el plan funcione de verdad en la vida real.',
      'These are the things most likely to reduce the value of the block if they are ignored.':
          'Estas son las cosas que más probablemente reduzcan el valor del bloque si las ignoras.',
      'These are the windows in the week where readiness should either be protected, restored, or spent carefully.':
          'Estas son las ventanas de la semana en las que la preparación debe protegerse, restaurarse o gastarse con cuidado.',
      'These live values now drive the actual game loop in the Game tab.':
          'Estos valores en vivo ya impulsan el bucle de juego real en la pestaña Juego.',
      'These rules make the coach easier to use under pressure, because the response is already decided before the moment gets noisy.':
          'Estas reglas hacen que el entrenador sea más fácil de usar bajo presión, porque la respuesta ya está decidida antes de que el momento se vuelva ruidoso.',
      'Third-Party Integrations': 'Integraciones de terceros',
      'Third-Party Services': 'Servicios de terceros',
      'This is a preview only — your logged numbers above stay untouched.':
          'Esto es solo una vista previa — tus números registrados arriba no se tocan.',
      'This is the capability map that takes the product from a good planner to a real performance coach.':
          'Este es el mapa de capacidades que lleva el producto de un buen planificador a un verdadero entrenador de rendimiento.',
      'This is the editorial layer behind the list.':
          'Esta es la capa editorial que hay detrás de la lista.',
      'This is the main athletics destination.':
          'Esta es la sección principal de atletismo.',
      'This is where athletics stops being generic and starts feeling like your own return loop.':
          'Aquí el atletismo deja de ser genérico y empieza a sentirse como tu propio bucle de retorno.',
      'This is where the coach decides whether the week should be protected, trimmed, or structurally rebuilt.':
          'Aquí el entrenador decide si la semana se protege, se recorta o se reconstruye de raíz.',
      'This is where the coach judges how the current 7-day horizon was actually absorbed, not just how it looked on paper.':
          'Aquí el entrenador juzga cómo se asimiló realmente el horizonte actual de 7 días, no solo cómo se veía sobre el papel.',
      'This is your personal newsroom queue, not just a bookmark pile.':
          'Esta es tu cola personal de la sala de redacción, no solo un montón de marcadores.',
      'This profile stays focused on the essentials first: identity, recovery, and the next practical lane. Deep diagnostics and command surfaces are still here, but only after you explicitly open them.':
          'Este perfil se centra primero en lo esencial: identidad, recuperación y el siguiente paso práctico. Los diagnósticos profundos y los paneles de control siguen aquí, pero solo cuando los abres tú mismo.',
      'This ring is meant to make the trend readable in one glance first, then explain the number on tap.':
          'Este anillo está pensado para que la tendencia se lea de un vistazo y para explicar el número al tocarlo.',
      'This section hit a snag.\\nTry again in a moment.':
          'Esta sección tuvo un problema.\\nInténtalo de nuevo en un momento.',
      'This sheet merges both worlds for the same day, so you can review food and workouts side by side.':
          'Esta hoja une ambos mundos para el mismo día, así puedes revisar la comida y los entrenamientos en paralelo.',
      'This will permanently delete this training session.':
          'Esto eliminará permanentemente esta sesión de entrenamiento.',
      'Timing windows': 'Ventanas de tiempo',
      'Tip: in Apple Health allow Sleep, Steps, Resting Heart Rate, HRV and Workouts. Then come back here and refresh.':
          'Consejo: en Apple Health permite Sueño, Pasos, Frecuencia cardíaca en reposo, HRV y Entrenamientos. Luego vuelve aquí y actualiza.',
      'To the maximum extent permitted by law, RUNCYRA shall not be liable for any indirect, incidental, special, consequential, or punitive damages, or any loss of profits or revenues, or loss of data arising out of your use or inability to use the App.':
          'En la máxima medida permitida por la ley, RUNCYRA no será responsable de daños indirectos, incidentales, especiales, consecuentes o punitivos, ni de la pérdida de beneficios o ingresos, ni de la pérdida de datos derivada del uso o de la imposibilidad de usar la App.',
      'To use certain features of the App, you may need to create an account. You are responsible for:\\n\\n• Maintaining the confidentiality of your login credentials\\n• All activities that occur under your account\\n• Notifying us immediately of any unauthorized use\\n\\nWe reserve the right to suspend or terminate accounts that violate these terms.':
          'Para usar ciertas funciones de la App puede que necesites crear una cuenta. Eres responsable de:\\n\\n• Mantener la confidencialidad de tus credenciales de acceso\\n• Toda la actividad que se produzca en tu cuenta\\n• Avisarnos de inmediato de cualquier uso no autorizado\\n\\nNos reservamos el derecho de suspender o cerrar las cuentas que incumplan estos términos.',
      'Today Card': 'Tarjeta de hoy',
      'Tomorrow preview': 'Vista previa de mañana',
      'Top List Board': 'Tabla de mejores marcas',
      'Total': 'Total',
      'Track each PB, unlock a level for every discipline and instantly see what mark unlocks the next tier.':
          'Registra cada PB, desbloquea un nivel en cada disciplina y ve al instante qué marca abre el siguiente escalón.',
      'Track meals, hydration and supplements with a much clearer day-by-day story.':
          'Registra comidas, hidratación y suplementos con una historia día a día mucho más clara.',
      'Track what the day is borrowing from tomorrow and what is paying it back.':
          'Sigue lo que el día le está pidiendo prestado al mañana y lo que se lo devuelve.',
      'Track your physical adaptation using actual Banister fitness curves and Gabbett ACWR ratio.':
          'Sigue tu adaptación física con curvas de fitness de Banister reales y el ratio ACWR de Gabbett.',
      'Train, race and build your athletics career.':
          'Entrena, compite y construye tu carrera atlética.',
      'Training Action Deck': 'Mazo de acciones de entrenamiento',
      'Training Calendar': 'Calendario de entrenamiento',
      'Training Load Diagnostics': 'Diagnóstico de la carga de entrenamiento',
      'Training Log': 'Registro de entrenamiento',
      'Training Pulse': 'Pulso del entrenamiento',
      'Training identity': 'Identidad de entrenamiento',
      'Training load is high (>75%). Risk of injury elevated. Consider a Recovery session.':
          'La carga de entrenamiento es alta (>75%). Riesgo de lesión elevado. Considera una sesión de recuperación.',
      'Traveling to start': 'En camino a la salida',
      'Trend': 'Tendencia',
      'Try again': 'Inténtalo de nuevo',
      'Try changing the region, source, or turning off the "official only" filter.':
          'Prueba a cambiar la región, la fuente o a desactivar el filtro "solo oficial".',
      'Turn recovery debt into a concrete repayment plan.':
          'Convierte la deuda de recuperación en un plan de amortización concreto.',
      'Turn the list into a quick editorial read: where the freshest marks came from, who owns the strongest venue signal, and what nation is showing up repeatedly near the top.':
          'Convierte la lista en una lectura editorial rápida: de dónde salieron las marcas más recientes, quién tiene la señal de sede más fuerte y qué país aparece una y otra vez cerca de la cabeza.',
      'Unable to load Game Mode right now.':
          'No se puede cargar el modo de juego en este momento.',
      'Unlock badges in the Challenges tab!':
          '¡Desbloquea insignias en la pestaña Retos!',
      'Updating biological cues...': 'Actualizando señales biológicas...',
      'Use this for cold, fever, systemic symptoms, or feeling clearly unwell.':
          'Úsalo si tienes resfriado, fiebre, síntomas sistémicos o te sientes claramente mal.',
      'Use this when there is a mechanical issue, not just normal fatigue.':
          'Usa esto cuando haya un problema mecánico, no solo fatiga normal.',
      'User Accounts': 'Cuentas de usuario',
      'Using Mifflin-St Jeor equation and athletic multipliers for precision results.':
          'Usa la ecuación de Mifflin-St Jeor y multiplicadores deportivos para obtener resultados precisos.',
      'VO2MAX ESTIMATE': 'ESTIMACIÓN DE VO2MAX',
      'VO2 Max Estimate': 'Estimación de VO2 Max',
      'Heart Rate Zones': 'Zonas de frecuencia cardíaca',
      'Pace Zones': 'Zonas de ritmo',
      'Power Zones': 'Zonas de potencia',
      'Speed Zones': 'Zonas de velocidad',
      'Running Power Zones': 'Zonas de potencia de carrera',
      'Cycling Power Zones': 'Zonas de potencia de ciclismo',
      'Equipment & Gear': 'Equipamiento y zapatillas',
      'Track mileage, wear limits, and optimal gear rotation across training sessions.':
          'Haz un seguimiento del kilometraje, los límites de desgaste y la rotación óptima de equipamiento.',
      'Linked runs and rides feed mileage directly into your shoes and bikes.':
          'Las carreras y salidas vinculadas suman kilómetros automáticamente a tus zapatillas y bicicletas.',
      'Sensors & Telemetry': 'Sensores y telemetría',
      'Sensor Diagnostics': 'Diagnóstico de sensores',
      'Biometric Signals Overview': 'Resumen de señales biométricas',
      'Test Sensors & Haptics': 'Probar sensores y háptica',
      'Recommended Next Step': 'Siguiente paso recomendado',
      'Connected Telemetry Sources': 'FUENTES DE TELEMETRÍA CONECTADAS',
      'Scanning sensor signals...': 'Escaneando señales de sensores...',
      'Sensor diagnostics complete': 'Diagnóstico de sensores completado',
      'Train': 'Entrenar',
      'Waiting for data': 'Esperando datos',
      'Unlocked': 'Desbloqueado',
      'Required Data': 'Datos requeridos',
      'Signal Status': 'Estado de la señal',
      'VYZVAT NA SOUBOJ (RIVAL PACE CHALLENGE)':
          'RETAR A DUELO (RIVAL PACE CHALLENGE)',
      'View all': 'Ver todo',
      'Visual Directory Map': 'Mapa Visual del Directorio',
      'Vygenerovat coach week': 'Generar coach week',
      'WEEKEND CLAN RAID EVENT': 'EVENTO DE RAID DE CLAN DE FIN DE SEMANA',
      'WHY THIS MATTERS': 'POR QUÉ IMPORTA',
      'WIND-AIDED': 'CON VIENTO A FAVOR',
      'Waiting for enough synced data':
          'Esperando suficientes datos sincronizados',
      'Waiting for signal': 'Esperando señal',
      'Watch ads, earn XP, support the game':
          'Mira anuncios, gana XP, apoya el juego',
      'Watching rewarded ads helps keep the game online, keeps updates moving and makes the free XP loop possible for everyone.':
          'Ver anuncios recompensados ayuda a mantener el juego en línea, impulsa las actualizaciones y hace posible el bucle de XP gratuito para todos.',
      'Watchlist Signals': 'Señales de la lista de seguimiento',
      'We collect information you provide directly to us, such as:\\n\\n• Account information (name, email, profile picture)\\n• Training data (activities, routes, heart rate, pace, elevation)\\n• Equipment information (shoes, bikes)\\n• Personal records and achievements\\n\\nWe also collect data from connected services like Strava, including your activities and performance metrics.':
          'Recopilamos la información que nos facilitas directamente, como por ejemplo:\\n\\n• Datos de la cuenta (nombre, correo electrónico, foto de perfil)\\n• Datos de entrenamiento (actividades, rutas, frecuencia cardíaca, ritmo, desnivel)\\n• Información del equipamiento (zapatillas, bicicletas)\\n• Récords personales y logros\\n\\nTambién recopilamos datos de servicios conectados como Strava, incluidas tus actividades y métricas de rendimiento.',
      'We may integrate with third-party services like Strava. These services have their own privacy policies, and we encourage you to review them. We are not responsible for the privacy practices of any third-party services.':
          'Es posible que nos integremos con servicios de terceros como Strava. Estos servicios tienen sus propias políticas de privacidad y te recomendamos que las revises. No somos responsables de las prácticas de privacidad de ningún servicio de terceros.',
      'We may terminate or suspend your access to the App immediately, without prior notice, for any reason, including breach of these Terms. Upon termination, your right to use the App will cease.':
          'Podemos cancelar o suspender tu acceso a la App de inmediato, sin aviso previo y por cualquier motivo, incluido el incumplimiento de estos Términos. Al cancelarse, tu derecho a usar la App queda extinguido.',
      'We may update this Privacy Policy from time to time. We will notify you of any changes by posting the new policy in the app and updating the "Last updated" date.':
          'Podemos actualizar esta Política de Privacidad de vez en cuando. Te notificaremos cualquier cambio publicando la nueva política en la app y actualizando la fecha "Última actualización".',
      'We reserve the right to modify these Terms at any time. We will notify you of significant changes by posting the updated terms in the App. Your continued use of the App after such modifications constitutes your acceptance of the modified terms.':
          'Nos reservamos el derecho a modificar estos Términos en cualquier momento. Te informaremos de los cambios importantes publicando los términos actualizados en la App. Si sigues usando la App tras esas modificaciones, aceptas los términos modificados.',
      'We use the information we collect to:\\n\\n• Provide, maintain, and improve our services\\n• Track your training progress and performance\\n• Calculate training zones, streaks, and achievements\\n• Sync data with connected third-party services\\n• Send you notifications about your training\\n• Ensure data accuracy and security':
          'Usamos la información que recopilamos para:\\n\\n• Prestar, mantener y mejorar nuestros servicios\\n• Seguir tu progreso y tu rendimiento en el entrenamiento\\n• Calcular zonas de entrenamiento, rachas y logros\\n• Sincronizar datos con servicios de terceros conectados\\n• Enviarte notificaciones sobre tu entrenamiento\\n• Garantizar la exactitud y la seguridad de los datos',
      'Week volatility': 'Volatilidad de la semana',
      'Weekly Review': 'Revisión semanal',
      'Weekly architecture': 'Arquitectura de la semana',
      'Weekly compliance': 'Cumplimiento semanal',
      'Weekly strategy memo': 'Memo estratégico semanal',
      'Welcome Back Replay': 'Repetición de bienvenida',
      'What To Do Today': 'Qué hacer hoy',
      'What it means now': 'Qué significa ahora',
      'What the effort means': 'Qué significa el esfuerzo',
      'What to do': 'Qué hacer',
      'What to log next': 'Qué registrar a continuación',
      'What today should look like, and how the next 6 days are likely to evolve if you follow the coach cleanly.':
          'Cómo debería ser el día de hoy y cómo evolucionarán probablemente los próximos 6 días si sigues al entrenador sin desviarte.',
      'Why The Score Moved': 'Por Qué Se Movió La Puntuación',
      'Winter': 'Invierno',
      'Workload Index (ACWR)': 'Índice de carga (ACWR)',
      'Workout analysis': 'Análisis del entrenamiento',
      'World Archive Expansion': 'Expansión del archivo mundial',
      'World, European, and regional news in one place':
          'Noticias mundiales, europeas y regionales en un solo lugar',
      'YOU': 'TÚ',
      'You agree to use the App only for lawful purposes and in accordance with these Terms. You shall not:\\n\\n• Use the App in any way that violates applicable laws\\n• Attempt to gain unauthorized access to any systems\\n• Interfere with or disrupt the App or servers\\n• Transmit any harmful code or malicious content\\n• Impersonate any person or entity':
          'Aceptas usar la App únicamente con fines lícitos y de acuerdo con estos Términos. No podrás:\\n\\n• Usar la App de cualquier forma que infrinja las leyes aplicables\\n• Intentar obtener acceso no autorizado a cualquier sistema\\n• Interferir en la App o los servidores, o interrumpirlos\\n• Transmitir código dañino o contenido malicioso\\n• Suplantar a cualquier persona o entidad',
      'You have the right to:\\n\\n• Access your personal data\\n• Correct inaccurate data\\n• Delete your account and data\\n• Export your data in a portable format\\n• Opt out of certain data collection\\n\\nTo exercise these rights, please contact us through the app.':
          'Tienes derecho a:\\n\\n• Acceder a tus datos personales\\n• Corregir datos inexactos\\n• Eliminar tu cuenta y tus datos\\n• Exportar tus datos en un formato portátil\\n• Rechazar cierta recopilación de datos\\n\\nPara ejercer estos derechos, contáctanos a través de la aplicación.',
      'Your Rights': 'Tus derechos',
      'Your dashboard is simplified to reduce cognitive load. Re-enable Athlete or Experimental mode under settings at any time.':
          'Tu panel está simplificado para reducir la carga cognitiva. Puedes volver a activar el modo Atleta o Experimental en los ajustes cuando quieras.',
      'Your data is stored securely using industry-standard encryption. We use AWS Serverless as our backend service provider, which maintains appropriate security certifications and protocols.\\n\\nYou can export or delete your data at any time through the app settings.':
          'Tus datos se almacenan de forma segura con cifrado de estándar del sector. Usamos AWS Serverless como proveedor de backend, que mantiene las certificaciones y los protocolos de seguridad adecuados.\\n\\nPuedes exportar o eliminar tus datos en cualquier momento desde los ajustes de la aplicación.',
      'Your locker becomes more valuable when it behaves like a rotation advisor, not just a catalog of shoes and gear.':
          'Tu taquilla vale más cuando actúa como un asesor de rotación y no como un simple catálogo de zapatillas y material.',
      'Your monthly training cockpit with streaks, load and daily rhythm in one place.':
          'Tu cabina de mando mensual del entrenamiento, con rachas, carga y ritmo diario en un solo lugar.',
      'Your profile XP just became more valuable, because Game Mode spends the same wallet.':
          'Tu XP de perfil ahora vale más, porque el Modo Juego gasta de la misma cartera.',
      'Zone Intel': 'Intel de zonas',
      'Zone snapshot': 'Resumen de la zona',
      'built for motion': 'hecho para el movimiento',
      'entries': 'entradas',
      'kilometers': 'kilómetros',
      'loading experience': 'cargando experiencia',
      'profile level': 'nivel de perfil',
      'session slots': 'espacios de sesión',
      'tier': 'nivel',
      '⚡ FIRED UP': '⚡ A TOPE',
      '✨ 9:16 Ultra HD Story rendered and copied to clipboard!':
          '✨ ¡Historia 9:16 Ultra HD renderizada y copiada al portapapeles!',
      '🔥 HOT': '🔥 AL ROJO',
      'Lane': 'Calle',
      'Pin': 'Fijar',
      'Unpin': 'Quitar',
      // Second localisation wave.
      '(YOU)': '(TÚ)',
      '+1.8 T-score': '+1.8 T-score',
      '+100 GET': '+100 GET',
      '+110% browning': '+110% pardeamiento',
      '+120% ribozomy': '+120% ribosomas',
      '+150 XP (Agility & Strength)': '+150 XP (agilidad y fuerza)',
      '+32% novotvorba': '+32% neoformación',
      '+38% K+ / H+ ionty': '+38% iones K+ / H+',
      '+48% exprese': '+48% expresión',
      '+64% plasticita': '+64% plasticidad',
      '+64% transport': '+64% transporte',
      '+74% sekrece': '+74% secreción',
      '+76% proliferace': '+76% proliferación',
      '+78% exprese': '+78% expresión',
      '+82% aktivita': '+82% actividad',
      '+82% anabolismus': '+82% anabolismo',
      '+85% Tyr397': '+85% Tyr397',
      '+88% euchromatin': '+88% eucromatina',
      '+92% neurotrofin': '+92% neurotrofinas',
      '+94% indukce': '+94% de inducción',
      '-1.2 mmHg': '-1.2 mmHg',
      '-3 hod': '-3 h',
      '-42% 5-mC metylace': '-42% metilación 5-mC',
      '-6 hod': '-6 h',
      '-68% smyk na L4-S1': '-68% cizalla en L4-S1',
      '0 min': '0 min',
      '0.35 mL/min': '0.35 mL/min',
      '0.38 MPa': '0.38 MPa',
      '0.8 (Undertrained)': '0,8 (subentrenado)',
      '0.85 mol/mol': '0.85 mol/mol',
      '1.3 (Sweet Spot)': '1.3 (Sweet Spot)',
      '1.42 MPa (14 bar)': '1.42 MPa (14 bar)',
      '1.42 mV RMS': '1.42 mV RMS',
      '1.5 (Danger)': '1.5 (peligro)',
      '1.8 μM peak': '1.8 μM pico',
      '10 minut (Zrychleno)': '10 minutos (acelerado)',
      '100 BPM (Regenerace)': '100 BPM (Recuperación)',
      '100% feature engagement! All registered features have active usage logs.':
          '¡100% de uso de funciones! Todas las funciones registradas tienen registros de uso activos.',
      '12.8 µmol/g/min': '12.8 µmol/g/min',
      '130 mm H₂O hydrostatika': '130 mm H₂O hidrostática',
      '14.5 mmHg': '14.5 mmHg',
      '148 BPM': '148 BPM',
      '155 mmol/kg': '155 mmol/kg',
      '165/82 mmHg': '165/82 mmHg',
      '18% posun spektra': '18% desplazamiento espectral',
      '19.2 L/min': '19.2 L/min',
      '19:35 min (3:55/km)': '19:35 min (3:55/km)',
      '2.8 μL/min/g': '2.8 μL/min/g',
      '22 mmHg': '22 mmHg',
      '24 mmol/kg': '24 mmol/kg',
      '25 minut (Standard)': '25 minutos (Estándar)',
      '25% recoil tah': '25% de tirón de retroceso',
      '25k mol/s': '25k mol/s',
      '280 kPa': '280 kPa',
      '340 kPa': '340 kPa',
      '360° SKEN...': 'ESCANEO 360°...',
      '38 μmol/g/s': '38 μmol/g/s',
      '380 mmol/kg': '380 mmol/kg',
      '3D CEREBRAL SCANNER': 'ESCÁNER CEREBRAL 3D',
      '3D HOLOSKEN GLB': '3D HOLOSKEN GLB',
      '3D SPATIAL AUDIO CO-RUNNER HUD':
          'AUDIO ESPACIAL 3D – HUD DEL COMPAÑERO DE CARRERA',
      '3D SPATIAL PACING & ACOUSTIC CO-RUNNER':
          'RITMO ESPACIAL 3D Y CORREDOR ACOMPAÑANTE ACÚSTICO',
      '42 mmHg': '42 mmHg',
      '420 kPa': '420 kPa',
      '45 minut (Deep work)': '45 minutos (Deep work)',
      '6.5 cm posun': '6,5 cm de desplazamiento',
      '6.8 mmol/L': '6.8 mmol/L',
      '62 mL/kg/min': '62 mL/kg/min',
      '64 mmol/kg/pH': '64 mmol/kg/pH',
      '68 mmol/kg': '68 mmol/kg',
      '74 mL/100g/min': '74 mL/100g/min',
      '78% hydratace': '78% hidratación',
      '8.4% objemu': '8.4% del volumen',
      '9.5 mmHg': '9.5 mmHg',
      '90 min': '90 min',
      '94% saturace': '94% de saturación',
      '95 MPa UTS': '95 MPa UTS',
      '9:16 Story Studio': '9:16 Story Studio',
      'A command center that explains what to do next.':
          'Un centro de mando que te dice qué hacer a continuación.',
      'A fast self-check helps explain noisy recovery days and gives you the same behavioural depth as coaching apps, without backend AI cost.':
          'Una autoevaluación rápida ayuda a explicar los días de recuperación irregulares y te da la misma profundidad conductual que las apps de entrenamiento, sin coste de IA en el backend.',
      'A first stack that fits the user before the user has to figure it out.':
          'Un primer stack que te encaja antes de que tengas que averiguarlo tú.',
      'A forward view that shows where the curve is bending.':
          'Una vista hacia delante que muestra hacia dónde se está curvando la tendencia.',
      'A plan that gets confirmed is stronger than a plan that just gets shared.':
          'Un plan que se confirma es más fuerte que un plan que solo se comparte.',
      'A week with rhythm beats a week full of effort.':
          'Una semana con ritmo vale más que una semana llena de esfuerzo.',
      'ACETYLACE H3K9/27ac:': 'ACETILACIÓN H3K9/27ac:',
      'ACHIEVEMENTS': 'LOGROS',
      'ACTIVE': 'ACTIVO',
      'ACTIVE CONTRACT': 'CONTRATO ACTIVO',
      'ACTIVITY PHOTO OVERLAY & BRAND PROMO STUDIO':
          'SUPERPOSICIÓN DE FOTOS DE ACTIVIDAD & ESTUDIO DE PROMOCIÓN DE MARCA',
      'AChE CLEARANCE:': 'ACLARAMIENTO DE AChE:',
      'ADAPTACE & MONITOR STAGNACE': 'ADAPTACIÓN & MONITOR DE ESTANCAMIENTO',
      'AI Autopilot Plan': 'Plan de autopiloto AI',
      'AI Coaching Insights': 'Perspectivas del coach de IA',
      'AI Shadow Duel': 'Duelo contra la sombra de la IA',
      'AKCE': 'ACCIONES',
      'AKTIVACE Pax7+:': 'ACTIVACIÓN Pax7+:',
      'AKTIVOVAT': 'ACTIVAR',
      'ALCHYMIE': 'ALQUIMIA',
      'ALTITUDE ACCLIMATIZATION & EPO RESPONSE':
          'ACLIMATACIÓN A LA ALTITUD Y RESPUESTA DE EPO',
      'ANALYTICS & PRODUCT HEALTH': 'ANALÍTICA & SALUD DEL PRODUCTO',
      'ANNULUS SMYK:': 'CIZALLA DEL ANILLO:',
      'AR Conquest District': 'Distrito de conquista AR',
      'ATHLETE STATS': 'ESTADÍSTICAS DEL ATLETA',
      'AUDIO': 'AUDIO',
      'Academy lesson marked as mastered.':
          'Lección de la academia marcada como dominada.',
      'Academy progress should stay tied to real-world evidence instead of drifting into theory.':
          'El progreso en la academia debe seguir anclado a evidencia real en lugar de derivar hacia la teoría.',
      'Accent Color': 'Color de acento',
      'Accountability Coach': 'Coach de compromiso',
      'Action Window': 'Ventana de acción',
      'Active protocol cleared.': 'Protocolo activo borrado.',
      'Active sprint cleared.': 'Sprint activo borrado.',
      'Acute / Chronic Load': 'Carga aguda / crónica',
      'Adaptace plazmy, EPO stimulace a hematokrit:':
          'Adaptación del plasma, estimulación de EPO y hematocrito:',
      'Adaptive Alerts': 'Alertas adaptativas',
      'Adaptive Setup': 'Configuración adaptativa',
      'Add': 'Añadir',
      'Add coach seat': 'Añadir plaza de entrenador',
      'Add ingredients with an exact amount so this can be logged fast later.':
          'Añade los ingredientes con una cantidad exacta para poder registrarlo rápido después.',
      'Add package lane': 'Añadir carril de paquetes',
      'Advanced command signals': 'Señales de mando avanzadas',
      'Aero & Running Economy': 'Aerodinámica y economía de carrera',
      'Alert Routing': 'Enrutamiento de alertas',
      'Alfa-motoneurony': 'Motoneuronas alfa',
      'All types': 'Todos los tipos',
      'Athlete Card': 'Ficha del atleta',
      'Athlete Profile': 'Perfil del atleta',
      'Athlete card sharing was dismissed.':
          'Se ha cancelado el envío de la tarjeta del atleta.',
      'Autopilot Day': 'Día en piloto automático',
      'Away for ': 'Ausente durante ',
      'BACKGROUND SYNC QUEUE MONITOR':
          'MONITOR DE LA COLA DE SINCRONIZACIÓN EN SEGUNDO PLANO',
      'BANISTER TAPER & SUPERCOMPENSATION MODEL':
          'TAPERING BANISTER & MODELO DE SUPERCOMPENSACIÓN',
      'BENEFIT PRO ATLETA: ': 'BENEFICIO PARA EL ATLETA: ',
      'BIO-AURA VYVEZENA DO MATRICE!': '¡BIO-AURA EXPORTADA A LA MATRIZ!',
      'BPM': 'BPM',
      'Back to newsroom': 'Volver a noticias',
      'Bio-XP Progres': 'Progreso de Bio-XP',
      'Breakfasts, snacks, lunches, dinners, buchty and workout meals with filters, ingredients, steps and 1-serving Library saves.':
          'Desayunos, tentempiés, comidas, cenas, buchty y comidas de entrenamiento con filtros, ingredientes, pasos y guardado de raciones individuales en la Biblioteca.',
      'Build meals that are actually good.':
          'Crea comidas que de verdad merezcan la pena.',
      'Build your own operating system':
          'Construye tu propio sistema operativo',
      'C:F RATIO:': 'RATIO C:F:',
      'CALCULATED COMPARISON': 'COMPARACIÓN CALCULADA',
      'CALIBRATE SWEAT RATE': 'CALIBRAR TASA DE SUDORACIÓN',
      'CARBON': 'CARBONO',
      'CGM disconnected': 'CGM desconectado',
      'CLEARANCE p62:': 'ACLARAMIENTO DE p62:',
      'CLOSE': 'CERRAR',
      'CNS DIAGNOSTIKA NEUROLOGA (CZ)': 'DIAGNÓSTICO NEUROLÓGICO DEL SNC (CZ)',
      'CNS OBNOVA': 'RECUPERACIÓN DEL SNC',
      'CNS: ': 'SNC: ',
      'CO Z TOHO PLYNE': 'QUÉ IMPLICA',
      'COACH': 'ENTRENADOR',
      'COACH ANALYSIS': 'ANÁLISIS DEL ENTRENADOR',
      'COACH FEEDBACK': 'FEEDBACK DEL ENTRENADOR',
      'COLOR DOPPLER:': 'DÓPPLER COLOR:',
      'COMMAND CENTER': 'CENTRO DE MANDO',
      'COMPETITION TYPE': 'TIPO DE COMPETICIÓN',
      'COPY & SHARE': 'COPIAR Y COMPARTIR',
      'CORE SYSTEM CONNECTIVITY': 'CONECTIVIDAD DEL SISTEMA CENTRAL',
      'CORE: ': 'CORE: ',
      'CREATE YOUR ATHLETE': 'CREA TU ATLETA',
      'CRIT': 'CRIT',
      'CROSSOVER POINT: TUKY vs. SACHARIDY':
          'CROSSOVER POINT: GRASAS vs. CARBOHIDRATOS',
      'CYBER DECK: SYSTEM HEALTH': 'CYBER DECK: ESTADO DEL SISTEMA',
      'CYTOSOL [Ca²⁺]:': 'CITOSOL [Ca²⁺]:',
      'Career Summary': 'Resumen de carrera',
      'Cena': 'Precio',
      'Cena kompletu': 'Precio del conjunto',
      'Cena upgradu budovy': 'Precio de mejora del edificio',
      'Challenge Control Center': 'Centro de control de retos',
      'Challenge Wall': 'Muro de retos',
      'Challenges that steer behaviour, not just celebrate it.':
          'Retos que dirigen el comportamiento, no que solo lo celebran.',
      'Choose Training': 'Elige entrenamiento',
      'Choose a sensor path. This app uses CGM as a trust multiplier for meal decoding, not just as another raw graph.':
          'Elige una vía de sensor. Esta app usa el CGM como multiplicador de confianza al descodificar las comidas, no como otro gráfico en bruto.',
      'Choose not only the move, but the right force behind it.':
          'Elige no solo el movimiento, sino también la fuerza correcta detrás de él.',
      'Choose the refresh path most likely to still look smart after the next real signal arrives.':
          'Elige la vía de actualización que siga teniendo sentido cuando llegue la próxima señal real.',
      'Choose the right alert force, not just the right alert topic.':
          'Elige la intensidad correcta de la alerta, no solo el tema correcto.',
      'Choose the right move only when the timing has earned it.':
          'Elige el movimiento correcto solo cuando el momento se lo haya ganado.',
      'Clear': 'Borrar',
      'Co-Runner (3D)': 'Compañero de carrera (3D)',
      'Coach': 'Entrenador',
      'Coach Ops Command': 'Centro de mando del entrenador',
      'Coach operations with real signal behind it.':
          'Operaciones de entrenamiento con señal real detrás.',
      'Coach picks': 'Selección del entrenador',
      'Recommended workouts for current phase':
          'Entrenamientos recomendados para la fase actual',
      'Workout detail': 'Detalle del entrenamiento',
      'WORKOUT PROFILE': 'Perfil del entrenamiento',
      'Intervals & Recovery': 'Intervalos y recuperación',
      'Threshold Tempo': 'Ritmo de umbral',
      'Aerobic Base': 'Base aeróbica',
      'Full Session': 'Sesión completa',
      'Active recovery': 'Recuperación activa',
      'Steady base': 'Base estable',
      'Speed & intervals': 'Velocidad e intervalos',
      'Trails & mixed': 'Senderos y variedad',
      'Coach rebuilt the week from your availability and data.':
          'El entrenador reconstruyó la semana a partir de tu disponibilidad y tus datos.',
      'Command Deck': 'Puente de mando',
      'Command Deck unavailable': 'Command Deck no disponible',
      'Commerce Command': 'Centro de mando comercial',
      'Commerce driven by outcomes, not billing noise.':
          'Comercio impulsado por resultados, no por ruido de facturación.',
      'Commitment loop reset.': 'Bucle de compromiso reiniciado.',
      'Community Command Center': 'Centro de mando de la comunidad',
      'Complete and close': 'Completar y cerrar',
      'Completion Loop': 'Bucle de finalización',
      'Confidence Envelope': 'Banda de confianza',
      'Confidence Preservation Planner':
          'Planificador de preservación de la confianza',
      'Confidence Recovery ETA': 'Estimación de recuperación de la confianza',
      'Configure 100 lifestyle, terrain, prehab, and nutrition variables driving the AI engine.':
          'Configura 100 variables de estilo de vida, terreno, prehab y nutrición que impulsan el motor AI.',
      'Connect CGM layer': 'Conectar capa CGM',
      'Connections are not enough. Decision quality is the goal.':
          'Las conexiones no bastan. El objetivo es la calidad de las decisiones.',
      'Content that knows when it matters.':
          'Contenido que sabe cuándo importa.',
      'Counterfactual Coach': 'Entrenador contrafactual',
      'Create a mission with its own target, social pressure, and consistency rule.':
          'Crea una misión con su propio objetivo, presión social y regla de constancia.',
      'Create custom habit': 'Crear hábito personalizado',
      'Create lane': 'Crear carril',
      'Create offer lane': 'Crear carril de ofertas',
      'Create seat': 'Crear plaza',
      'Crossover Point (AeT)': 'Punto de cruce (AeT)',
      'Current streak': 'Racha actual',
      'Custom habits let you turn coaching process into product: sunlight, caffeine cutoff, protein feedings, rehab work, breathwork, or any repeatable behaviour that moves outcomes.':
          'Los hábitos personalizados te permiten convertir el proceso de entrenamiento en producto: luz solar, hora límite de cafeína, tomas de proteína, trabajo de rehabilitación, respiración o cualquier conducta repetible que mueva los resultados.',
      'Customize': 'Personalizar',
      'Cyber-RPG Nexus': 'Cyber-RPG Nexus',
      'DEFAULT': 'PREDETERMINADO',
      'DEKOMPRESE / KONEC': 'DESCOMPRESIÓN / FIN',
      'DEMETYLACE PGC-1α:': 'DESMETILACIÓN PGC-1α:',
      'DETEKCE HYPERVENTILACE (RESPIRATION RATE)':
          'DETECCIÓN DE HIPERVENTILACIÓN (FRECUENCIA RESPIRATORIA)',
      'DNES': 'HOY',
      'DOBA KONTAKTU (L/R GCT)': 'TIEMPO DE CONTACTO (L/R GCT)',
      'DRAG ROTUJE (3D) • PINCH ZOOM • INERCIE':
          'ARRASTRAR ROTA (3D) • PINCH ZOOM • INERCIA',
      'Daily Tags And Notes': 'Etiquetas y notas diarias',
      'Daily cockpit': 'Cabina diaria',
      'Daily context saved': 'Contexto diario guardado',
      'Daily recovery check-in': 'Chequeo diario de recuperación',
      'Daily reward ladder': 'Escalera de recompensas diarias',
      'Data Truth': 'Veracidad de los datos',
      'Decide when waiting is smarter than refreshing right away.':
          'Decide cuándo esperar es más inteligente que actualizar de inmediato.',
      'Decision Validity Horizon': 'Horizonte de validez de la decisión',
      'Delete': 'Eliminar',
      'Den 1': 'Día 1',
      'Den 3': 'Día 3',
      'Den 5 (Dnes)': 'Día 5 (Hoy)',
      'Den adaptace': 'Día de adaptación',
      'Details': 'Detalles',
      'Device Signal Command': 'Control de señales del dispositivo',
      'Doba opory na zemi': 'Tiempo de contacto con el suelo',
      'Domov (0h)': 'Casa (0h)',
      'Done': 'Listo',
      'Draft suggested ticket': 'Redactar el ticket sugerido',
      'Drafting should feel like a return-worthy game loop, not just a tiny control buried inside athletics.':
          'El draft debería sentirse como un bucle de juego al que merece la pena volver, no como un control diminuto enterrado dentro del atletismo.',
      'Drill Sergeant': 'Sargento instructor',
      'EEG Neuro-Feedback': 'Neurofeedback EEG',
      'EHL / Tibialis ant.': 'EHL / Tibialis ant.',
      'ENZYM LOX:': 'ENZIMA LOX:',
      'EPO STIMULACE': 'ESTIMULACIÓN DE EPO',
      'EXCHANGES TIMING': 'TIMING DE LOS RELEVOS',
      'EXERGAMING & AUDIO ADVENTURE': 'EXERGAMING Y AVENTURA DE AUDIO',
      'EXPRESE': 'EXPRESIÓN',
      'EXPRESE UCP-1:': 'EXPRESIÓN DE UCP-1:',
      'Eat now': 'Comer ahora',
      'Edit': 'Editar',
      'Edit card details': 'Editar los datos de la ficha',
      'Elite retention': 'Retención de élite',
      'Enter your athlete name to continue':
          'Introduce el nombre de tu atleta para continuar',
      'Enter your result to auto-calculate Scientific 5-Zones.':
          'Introduce tu resultado para calcular automáticamente las 5 zonas científicas.',
      'Estimated VDOT Score': 'Puntuación VDOT estimada',
      'Event Hub': 'Centro de eventos',
      'Every command layer, one decision surface.':
          'Cada capa de mando, una sola superficie de decisión.',
      'Every serious number should point back to real synced signal.':
          'Cada número serio debe remitir a una señal real sincronizada.',
      'Execution Dose': 'Dosis de ejecución',
      'Execution runway': 'Margen de ejecución',
      'Experiment Sprint': 'Sprint de experimentación',
      'Experiment sprint started. Keep it clean and measurable.':
          'Sprint de experimento iniciado. Mantenlo limpio y medible.',
      'Explore the architecture and dependencies of Runcyra\\\'s 112+ modules.':
          'Explora la arquitectura y las dependencias de los más de 112 módulos de Runcyra.',
      'Export week to calendar': 'Exportar la semana al calendario',
      'Extenze palce a nohy': 'Extensión del dedo gordo y del pie',
      'FAK FOSFORYLACE:': 'FOSFORILACIÓN DE FAK:',
      'FAN REACTION': 'REACCIÓN DE LOS FANS',
      'FEATURE POPULARITY (ACCESS COUNT)': 'POPULARIDAD DE FUNCIONES (ACCESOS)',
      'FINISH & ATTACH': 'FINALIZAR Y ADJUNTAR',
      'FINISH PLANE (100.000m)': 'PLANO DE META (100.000m)',
      'FLOW INDEX': 'ÍNDICE DE FLOW',
      'FLOW STATE NEURO-PACING (MUSE EEG LINK)':
          'NEURO-PACING EN ESTADO DE FLOW (MUSE EEG LINK)',
      'FLUX SLC6A8:': 'FLUJO SLC6A8:',
      'FOCUS BODY': 'ENFOQUE EN EL CUERPO',
      'FOSFOKREATIN (PCr):': 'FOSFOCREATINA (PCr):',
      'FUSION %': 'FUSIÓN %',
      'Fallback Mode Orchestrator': 'Orquestador del modo de respaldo',
      'Fantasy Athletics': 'Atletismo fantasy',
      'FatMax maximum:': 'Máximo de FatMax:',
      'Featured first': 'Destacados primero',
      'Featured lesson': 'Lección destacada',
      'First-week focus': 'Foco de la primera semana',
      'Fitness Cookbook': 'Recetario fitness',
      'Forecast Command': 'Centro de previsión',
      'Forge a challenge': 'Forjar un reto',
      'Forma (TSB)': 'Forma (TSB)',
      'Forms that turn into priority, not paperwork.':
          'Formularios que se convierten en prioridad, no en papeleo.',
      'Formula: Max HR = 220 - Age is just an estimate. For accurate zones, do a max HR test.':
          'Fórmula: FC máx. = 220 - edad es solo una estimación. Para zonas precisas, hazte una prueba de FC máxima.',
      'Free XP': 'XP libres',
      'GEMINI COACH DIAGNOSTIKA (CZ)': 'GEMINI COACH DIAGNÓSTICO (CZ)',
      'GET COINY': 'CONSEGUIR COINS',
      'GLUT4 SENZITIVITA:': 'SENSIBILIDAD GLUT4:',
      'GLYK: ': 'GLYK: ',
      'GLYKOGEN': 'GLUCÓGENO',
      'GPS Route & Elevation Tracker': 'Rastreador de ruta GPS y desnivel',
      'Game': 'Juego',
      'Garmin (Multi-Band GNSS)': 'Garmin (GNSS multibanda)',
      'Glance first': 'Primero el vistazo',
      'Glucose Command Center': 'Glucosa y metabolismo',
      'Glucose checkpoint added': 'Punto de control de glucosa añadido',
      'Glucose without the dumb graph problem.':
          'Glucosa sin el problema de los gráficos tontos.',
      'Guild Pevnost 3D': 'Fortaleza del gremio 3D',
      'HEALTH SCORE': 'PUNTUACIÓN DE SALUD',
      'HISTORICAL PROGRESS ESTIMATES': 'ESTIMACIONES HISTÓRICAS DE PROGRESO',
      'HISTORIE POBYTU V HYPOXII': 'HISTORIAL DE EXPOSICIÓN A LA HIPOXIA',
      'HISTORIE STABILITY CHROMATIDY':
          'HISTORIAL DE ESTABILIDAD DE LA CROMÁTIDA',
      'HLASITOST:': 'VOLUMEN:',
      'HOTOVO': 'LISTO',
      'HYPOXIE 🚨': 'HIPOXIA 🚨',
      'Habit completion': 'Cumplimiento de hábitos',
      'Habits & Check-ins Command': 'Centro de hábitos y registros',
      'Head Coach': 'Entrenador jefe',
      'Health Records Vault': 'Bóveda de registros de salud',
      'Healthy': 'Saludable',
      'Here\\\'s what happened': 'Esto es lo que pasó',
      'High': 'Alto',
      'Hladina adaptace plazmy': 'Nivel de adaptación del plasma',
      'Hustota potu': 'Densidad del sudor',
      'Hydratace & Osmolalita': 'Hidratación & osmolalidad',
      'Hydration': 'Hidratación',
      'Hydration liters': 'Hidratación en litros',
      'H⁺ akumulace v cytosolu': 'Acumulación de H⁺ en el citosol',
      'I-strip / Y-strip aplikace': 'Aplicación de I-strip / Y-strip',
      'IAP VALSALVA:': 'IAP VALSALVA:',
      'INCOMING': 'ENTRANTE',
      'INDEX AKLIMATIZACE': 'ÍNDICE DE ACLIMATACIÓN',
      'INDEX OSMOLALITY KRVE': 'ÍNDICE DE OSMOLALIDAD SANGUÍNEA',
      'INDEX VAZODILATACE (93)': 'ÍNDICE DE VASODILATACIÓN (93)',
      'INJURY RISK': 'RIESGO DE LESIÓN',
      'INTEGRIN α7β1:': 'INTEGRINA α7β1:',
      'Import route from file': 'Importar ruta desde archivo',
      'Index sweat rate': 'Índice de tasa de sudoración',
      'Inhibice: 14%': 'Inhibición: 14%',
      'Inspect feature popularity, live latency budgets, and health scores.':
          'Revisa la popularidad de las funciones, los presupuestos de latencia en vivo y las puntuaciones de estado.',
      'Install Health Connect': 'Instalar Health Connect',
      'Intervention Memory': 'Memoria de intervenciones',
      'Intervention Queue': 'Cola de intervenciones',
      'JET LAG EXPEDITED RECOVERY SCHEDULE':
          'PLAN DE RECUPERACIÓN ACELERADA DEL JET LAG',
      'KALIBRACE SIMULACE': 'CALIBRACIÓN DE LA SIMULACIÓN',
      'KATEGORIE CVIKU:': 'CATEGORÍA DE EJERCICIO:',
      'KOLAGEN I / III:': 'COLÁGENO I / III:',
      'KOMPLET': 'PACK',
      'KOMPLETACE ULIC (CITYSTRIDES)': 'COMPLETADO DE CALLES (CITYSTRIDES)',
      'KONCENTRACE HYALURONANU:': 'CONCENTRACIÓN DE HIALURONANO:',
      'KONEC': 'FIN',
      'KONSOLIDOVAT A OBSADIT SEKTOR (CLAIM)':
          'CONSOLIDAR Y OCUPAR SECTOR (CLAIM)',
      'KREBS LINEAR': 'KREBS LINEAL',
      'KRYSTALY': 'CRISTALES',
      'KYBER-VLCI NA DOSAH!': '¡CIBERLOBOS AL ALCANCE!',
      'Kakao (Focus)': 'Cacao (Focus)',
      'Kaliper B-mode sonografie': 'Calibrador y ecografía en modo B',
      'Kapacita translace': 'Capacidad de traducción',
      'Know how long the current recommendation stays honest before it expires.':
          'Descubre cuánto tiempo sigue siendo válida la recomendación actual antes de que caduque.',
      'Kondice (CTL)': 'Forma física (CTL)',
      'Koupit': 'Comprar',
      'Koupit komplet': 'Comprar el pack',
      'Kurkuma (Shield)': 'Cúrcuma (Shield)',
      'L/R BALANC DOPADU': 'EQUILIBRIO DE IMPACTO L/R',
      'L4-L5 TLAK (IDP):': 'PRESIÓN L4-L5 (IDP):',
      'LAKTO-KYBER DRAGO': 'LAKTO-KYBER DRAGO',
      'LET\\\'S GO': '¡VAMOS!',
      'LIVE API TRACING BUFFER (CIRCULAR LOG)':
          'BÚFER DE TRAZAS DE API EN VIVO (LOG CIRCULAR)',
      'LIVE INTELLIGENCE LOG': 'REGISTRO DE INTELIGENCIA EN VIVO',
      'LIVE KINETIKA': 'CINÉTICA EN VIVO',
      'LIVE LATENCY VS PERFORMANCE BUDGETS':
          'LATENCIA EN VIVO FRENTE A PRESUPUESTOS DE RENDIMIENTO',
      'LIVE MUSCLE OXYGEN & 3D pacing TELEMETRY':
          'OXÍGENO MUSCULAR EN VIVO & TELEMETRÍA de 3D pacing',
      'LIVE PODOSKOP': 'PODOSCOPIO EN VIVO',
      'LIVE SARKOMERA (60 FPS)': 'SARCÓMERO EN VIVO (60 FPS)',
      'LIVE TELEMETRIE KLANU (EKG PULSY)':
          'TELEMETRÍA EN VIVO DEL CLAN (PULSOS EKG)',
      'LIVE TERMOGRAFIE': 'TERMOGRAFÍA EN VIVO',
      'LIVE TRANSKRIPTOM': 'TRANSCRIPTOMA EN VIVO',
      'LIVE rPPG FACE MESH': 'LIVE rPPG FACE MESH',
      'LOCKED': 'BLOQUEADO',
      'LOCUS OK': 'LOCUS OK',
      'Lab panel added to Health Records Vault':
          'Panel de laboratorio añadido a la bóveda de historial médico',
      'Latest first': 'Más recientes primero',
      'Launch forged challenge': 'Lanzar el reto forjado',
      'Launch intake': 'Iniciar la evaluación inicial',
      'Leaderboard #3': 'Clasificación #3',
      'Leaderboard #4': 'Clasificación #4',
      'Lesson board': 'Tablón de lecciones',
      'Library connection': 'Conexión con la biblioteca',
      'Limited mode': 'Modo limitado',
      'Live Glassmorphic Editor': 'Editor glassmorphic en vivo',
      'Live Race Companion': 'Acompañante de carrera en vivo',
      'Log Glucose Value': 'Registrar valor de glucosa',
      'Low': 'Bajo',
      'MAPA GENOMU': 'MAPA DEL GENOMA',
      'MENSTRUAL & HORMONE-DRIVEN LOAD ADJUSTER':
          'AJUSTE DE CARGA SEGÚN CICLO Y HORMONAS',
      'MEP AMPLITUDA (M1):': 'AMPLITUD MEP (M1):',
      'METATARZY I-V:': 'METATARSIANOS I-V:',
      'METODIKA PRO TAPER:': 'METODOLOGÍA PARA EL TAPER:',
      'MITOCHONDRIAL RESPIRATORY EXCHANGE RATIO':
          'COCIENTE DE INTERCAMBIO RESPIRATORIO MITOCONDRIAL',
      'MOJE KONTROLA: 48%': 'MI CONTROL: 48%',
      'MOJE STAMINA BODY': 'MIS PUNTOS DE RESISTENCIA',
      'MOMENT HYBNOSTI (L):': 'MOMENTO ANGULAR (L):',
      'MYGROWTH AKADEMIE': 'ACADEMIA MYGROWTH',
      'Maca (Power)': 'Maca (potencia)',
      'Manual glucose checkpoint added':
          'Punto de control manual de glucosa añadido',
      'Mark complete': 'Marcar como completado',
      'Mark reviewed': 'Marcar como revisado',
      'Matcha (Speed)': 'Matcha (velocidad)',
      'Mechanotransdukce tahu': 'Mecanotransducción de tracción',
      'Meet signal board': 'Panel de señales de la competición',
      'Mud and dirt splatters from tartan shoes accumulate dynamically in real time on the athlete uniform kit and skin. Heavy splattering indicates a wet, high-effort race.':
          'Las salpicaduras de barro y suciedad de las zapatillas sobre el tartán se acumulan de forma dinámica y en tiempo real sobre la equipación y la piel del atleta. Una salpicadura intensa indica una carrera mojada y a máximo esfuerzo.',
      'NASAZENO': 'EQUIPADO',
      'NEURO-KOKTEJL': 'NEURO-CÓCTEL',
      'NEUROTRANSMITTER SYNAPTIC DYNAMICS':
          'DINÁMICA SINÁPTICA DE NEUROTRANSMISORES',
      'NOW': 'AHORA',
      'NUCLEUS VODA:': 'NÚCLEO AGUA:',
      'Nad prahem LT2 (4.0)': 'Por encima del umbral LT2 (4.0)',
      'Next best moves': 'Siguientes mejores pasos',
      'Next reward': 'Próxima recompensa',
      'No POST request traces captured in circular buffer yet.':
          'Todavía no hay trazas de solicitudes POST capturadas en el búfer circular.',
      'No background sync jobs registered yet.':
          'Todavía no hay tareas de sincronización en segundo plano registradas.',
      'No data': 'Sin datos',
      'No data yet': 'Aún no hay datos',
      'No feature access events recorded yet.':
          'Todavía no se han registrado eventos de acceso a funciones.',
      'No new coaching insights at this moment. Continue your current routine!':
          'Por ahora no hay nuevas observaciones del entrenador. ¡Sigue con tu rutina actual!',
      'Not enough quality running data yet. VO2max is now estimated mainly from your strongest usable efforts, so easy recovery runs should not drag the value down as much.':
          'Todavía no hay suficientes datos de carrera de calidad. Ahora el VO2max se estima sobre todo a partir de tus esfuerzos utilizables más fuertes, así que los rodajes suaves de recuperación no deberían bajar tanto el valor.',
      'Not just checkboxes. Each habit keeps a target, streak, and weekly consistency so execution is obvious at a glance.':
          'No son solo casillas. Cada hábito guarda un objetivo, una racha y la constancia semanal, así que la ejecución se ve de un vistazo.',
      'Nutrition Lead': 'Responsable de nutrición',
      'Nutrition Overview': 'Resumen de nutrición',
      'O Shoewise Planneru': 'Acerca de Shoewise Planner',
      'OBRAT LC3-II:': 'RECAMBIO LC3-II:',
      'ODEMKNOUT': 'DESBLOQUEAR',
      'ODKAZ NA PERK': 'ENLACE AL PERK',
      'ODKAZ NA REGENERACI': 'REFERENCIA A LA RECUPERACIÓN',
      'OFFICIAL TV GRIT & WEAR TELEMETRY':
          'TELEMETRÍA DE TV OFICIAL DE GARRA Y DESGASTE',
      'OFFICIAL TV PHOTO FINISH TIMING':
          'CRONOMETRAJE OFICIAL DE TV CON FOTO FINISH',
      'OSMOPROTEKCE:': 'OSMOPROTECCIÓN:',
      'OUTGOING': 'SALIENTE',
      'OVERLAY KARTA VYVEZENA!': '¡TARJETA DE SUPERPOSICIÓN EXPORTADA!',
      'Open Fantasy Athletics': 'Abrir Fantasy Athletics',
      'Open World Athletics profile': 'Abrir el perfil de World Athletics',
      'Open app settings': 'Abrir ajustes de la app',
      'Open game shop': 'Abrir la tienda del juego',
      'Open ready-made breakfasts, lunches, dinners, desserts and 1-serving library saves.':
          'Abre desayunos, comidas, cenas y postres ya preparados, además de las recetas de una ración guardadas en la biblioteca.',
      'Open resource': 'Abrir recurso',
      'Open the lab and health vault so recovery decisions can lean on longer-horizon biological context, not only today\\\'s live device signals.':
          'Abre el laboratorio y la bóveda de salud para que las decisiones de recuperación se apoyen en un contexto biológico de mayor horizonte y no solo en las señales en vivo de hoy.',
      'Operating modes that make the next day executable.':
          'Modos de funcionamiento que hacen ejecutable el día siguiente.',
      'Osmolarita 285 mOsm/kg': 'Osmolaridad 285 mOsm/kg',
      'Outcome Timeline': 'Cronología de resultados',
      'PALEC (Hallux):': 'DEDO GORDO DEL PIE (Hallux):',
      'PATA (Heel strike):': 'TALÓN (Heel strike):',
      'PAUSE': 'PAUSA',
      'PENALIZACE VO2 MAX': 'PENALIZACIÓN DE VO2 MAX',
      'PHOTONIC BIOMODULATOR': 'BIOMODULADOR FOTÓNICO',
      'PINK1/PARKIN:': 'PINK1/PARKIN:',
      'PLACE': 'PUESTO',
      'PLNIT': 'LLENAR',
      'PNN DIGECE (MMP-9):': 'DIGESTIÓN DE PNN (MMP-9):',
      'POSTGRES DATA METRICS': 'MÉTRICAS DE DATOS DE POSTGRES',
      'POSUN MDF SPEKTRA:': 'DESPLAZAMIENTO DEL ESPECTRO MDF:',
      'POTVRDIT PROTOKOL': 'CONFIRMAR PROTOCOLO',
      'PRAHA STROMOVKA LOOP': 'CIRCUITO PRAHA STROMOVKA',
      'PREVIEW OVERLAY (INSTAGRAM STORY 9:16)':
          'SUPERPOSICIÓN DE VISTA PREVIA (INSTAGRAM STORY 9:16)',
      'PRO': 'PRO',
      'PRODUCT INTEL & METRICS': 'DATOS DE PRODUCTO Y MÉTRICAS',
      'PRODUKCE MOKU (CSF):': 'PRODUCCIÓN DE LÍQUIDO CEFALORRAQUÍDEO (CSF):',
      'PRONACE A DEVIACE CHODIDEL': 'PRONACIÓN Y DESVIACIÓN DE LOS PIES',
      'PUFR KAPACITA (β):': 'CAPACIDAD TAMPÓN (β):',
      'PUSH LIVE ACTIVITY TO OS': 'ENVIAR LIVE ACTIVITY AL OS',
      'Pacing Zone': 'Zona de ritmo',
      'Per serving': 'Por ración',
      'Performance Lab': 'Laboratorio de rendimiento',
      'Physio Rehab': 'Fisioterapia',
      'Pick breakfast, snack, lunch, dinner, dessert or workout meals, narrow it down by goal and time, then save 1 serving straight to Library.':
          'Elige desayuno, tentempié, comida, cena, postre o comidas de entrenamiento, filtra por objetivo y tiempo y guarda 1 ración directamente en la Biblioteca.',
      'Pinned': 'Fijado',
      'Plan Commitment': 'Compromiso con el plan',
      'Plan Export': 'Exportación del plan',
      'Plan acknowledged. The follow-through loop is now live.':
          'Plan confirmado. El bucle de seguimiento ya está activo.',
      'Plan copied to clipboard.': 'Plan copiado al portapapeles.',
      'Platform / Layout': 'Plataforma / diseño',
      'Please enter a valid reading': 'Introduce un valor válido',
      'Post-workout': 'Post-entrenamiento',
      'Power-stroke aktivita': 'Actividad del power stroke',
      'Prague Speedstars': 'Prague Speedstars',
      'Prah LT2: 4.0 mmol/L': 'Umbral LT2: 4.0 mmol/L',
      'Pre-built logic for the days that usually go sideways.':
          'Lógica preconfigurada para los días que suelen torcerse.',
      'Pre-workout': 'Antes del entrenamiento',
      'Preload the day before friction gets a vote.':
          'Prepara el día antes de que la fricción tenga voto.',
      'Preload the week before randomness writes it for you.':
          'Prepara la semana antes de que el azar la escriba por ti.',
      'Pressure Relief Proof': 'Prueba de alivio de presión',
      'Prevence desenzitizace': 'Prevención de la desensibilización',
      'Price whether the refresh is worth doing now, not just possible.':
          'Calcula si la renovación merece la pena ahora, no solo si es posible.',
      'Protect first': 'Proteger primero',
      'Protect strong decision confidence before it starts slipping.':
          'Protege tu alta confianza en las decisiones antes de que empiece a caer.',
      'Protein days': 'Días de proteína',
      'Protocol Command': 'Mando de protocolo',
      'Protocol activated.': 'Protocolo activado.',
      'Prove the intervention closed, then prove pressure moved.':
          'Demuestra que la intervención se cerró y luego que la presión se movió.',
      'Prove the whole system is unloading, not just one lucky metric.':
          'Comprueba que se está descargando todo el sistema, no solo una métrica afortunada.',
      'Push payload': 'Enviar payload',
      'QUADRICEPS DUAL SYNC (91)': 'SINCRONIZACIÓN DUAL DEL CUÁDRICEPS (91)',
      'RECOMMENDED NEXT STEPS': 'PRÓXIMOS PASOS RECOMENDADOS',
      'RECOVERY TREND': 'TENDENCIA DE RECUPERACIÓN',
      'REGENERACE': 'RECUPERACIÓN',
      'REHABILITACE / PREVENCE:': 'REHABILITACIÓN / PREVENCIÓN:',
      'REQUIREMENTS': 'REQUISITOS',
      'RESET KAMERY': 'REINICIAR CÁMARA',
      'RESET POHLEDU': 'RESTABLECER LA VISTA',
      'RESUME': 'REANUDAR',
      'REWARDS': 'RECOMPENSAS',
      'RIVALS': 'RIVALES',
      'RUNCYRA': 'RUNCYRA',
      'RUNCYRA PRO': 'RUNCYRA PRO',
      'RUNCYRA SPOTLIGHT': 'RUNCYRA SPOTLIGHT',
      'RUNCYRA TODAY': 'RUNCYRA HOY',
      'RYCHLOST DEOXYGENACE:': 'VELOCIDAD DE DESOXIGENACIÓN:',
      'RYCHLOST MFCV:': 'VELOCIDAD MFCV:',
      'Raise an alert only when the data and context really justify it.':
          'Lanza una alerta solo cuando los datos y el contexto realmente lo justifiquen.',
      'Rank the next move by leverage, not by noise.':
          'Ordena el siguiente movimiento por impacto, no por ruido.',
      'Rank the signals before they get a vote in the decision.':
          'Ordena las señales por peso antes de que tengan voto en la decisión.',
      'Rankings': 'Clasificaciones',
      'Record route live with GPS': 'Grabar la ruta en vivo con GPS',
      'Recovery Budget': 'Presupuesto de recuperación',
      'Recovery Center': 'Centro de recuperación',
      'Recovery Dashboard': 'Panel de recuperación',
      'Recovery check-in saved.': 'Check-in de recuperación guardado.',
      'Refresh signal map': 'Actualizar el mapa de señales',
      'Refresh the right decision layers in the right order after a real trigger fires.':
          'Actualiza las capas de decisión correctas en el orden correcto cuando salta un disparador real.',
      'Rekalibrovat': 'Recalibrar',
      'Relaxace myofibril': 'Relajación de las miofibrillas',
      'Remember what repeatedly reduced pressure, not just what looked smart once.':
          'Recuerda lo que redujo la presión repetidamente, no solo lo que pareció inteligente una vez.',
      'Remodelace perimyzia': 'Remodelación del perimisio',
      'Remove': 'Quitar',
      'Remove ticket': 'Eliminar ticket',
      'Replaying API Request...': 'Reproduciendo solicitud API...',
      'Reset commitment loop': 'Restablecer el bucle de compromiso',
      'Resource Vault Command': 'Control de la bóveda de recursos',
      'Result copied to clipboard — paste anywhere to share!':
          'Resultado copiado al portapapeles — ¡pégalo donde quieras para compartirlo!',
      'Revalidation Cascade': 'Cascada de revalidación',
      'Revalidation Deferral': 'Aplazamiento de la revalidación',
      'Revalidation ROI': 'ROI de revalidación',
      'Revalidation Regret Minimizer':
          'Minimizador de arrepentimiento en la revalidación',
      'Review Inbox Command': 'Revisar bandeja de entrada',
      'Review health records': 'Revisar los registros de salud',
      'Rhythm Trainer': 'Entrenador de ritmo',
      'Riegel Race Predictions': 'Predicciones de carrera de Riegel',
      'Route recorded successfully': 'Ruta registrada correctamente',
      'Rule Engine': 'Motor de reglas',
      'Run change like a sprint, not like a vague intention.':
          'Ejecuta el cambio como un sprint, no como una intención vaga.',
      'RunCyra Academy': 'Academia RunCyra',
      'Runcyra PLUS': 'Runcyra PLUS',
      'Runcyra PRO': 'Runcyra PRO',
      'SASP TOXICITA': 'TOXICIDAD SASP',
      'SATURACE SpO₂:': 'SATURACIÓN SpO₂:',
      'SAVE ROUTE': 'GUARDAR RUTA',
      'SCANNING GENOME: ': 'ESCANEO DEL GENOMA: ',
      'SDNN (VARIABILITA)': 'SDNN (VARIABILIDAD)',
      'SEKTOR DOBYT!': '¡SECTOR CONQUISTADO!',
      'SELECT': 'SELECCIONAR',
      'SIGN DEAL': 'FIRMAR CONTRATO',
      'SIMULACE RAMP-TESTU VENTILACE PLIC':
          'SIMULACIÓN DEL TEST DE RAMPA DE VENTILACIÓN PULMONAR',
      'SIMULOVAT CVIK': 'SIMULAR EJERCICIO',
      'SKEN ALARMU': 'ESCANEO DE ALARMA',
      'SKENER ZRANITELNOSTI & PREVENCE (ACWR)':
          'ESCÁNER DE VULNERABILIDAD & PREVENCIÓN (ACWR)',
      'SKIN: ': 'SKIN: ',
      'SMAZAT DNA PROFIL Z LOCKERU': 'BORRAR EL PERFIL DNA DEL LOCKER',
      'SOIL MUD SPLATTER': 'SALPICADURAS DE BARRO',
      'SOVA': 'BÚHO',
      'SPEKTROGRAM EXPRESE mRNA': 'ESPECTROGRAMA DE EXPRESIÓN DE ARNm',
      'SPEKTRUM (660nm vs 850nm)': 'ESPECTRO (660nm vs 850nm)',
      'SPO2 SATURACE & HORIZONT HYPOXIE':
          'SATURACIÓN SPO2 & HORIZONTE DE HIPOXIA',
      'SPONSORS': 'PATROCINADORES',
      'SPUSTIT VAGUS RESET PROTOKOL': 'INICIAR PROTOCOLO DE REINICIO VAGAL',
      'START': 'INICIAR',
      'START GPS TRACKING': 'INICIAR SEGUIMIENTO GPS',
      'STATUS AI AUTOPILOTA': 'ESTADO DEL AUTOPILOTO DE IA',
      'STATUS DNA CHROMOSOMU': 'ESTADO DEL DNA DEL CROMOSOMA',
      'STATUS: ZEN MISTR': 'ESTADO: MAESTRO ZEN',
      'STOP': 'DETENER',
      'STRAIN BUDGET': 'PRESUPUESTO DE CARGA',
      'STRIDE RECOIL & STIFFNESS': 'RETROCESO ELÁSTICO DE LA ZANCADA Y RIGIDEZ',
      'SWEAT SODIUM LOSS & OSMOTIC BALANCE':
          'PÉRDIDA DE SODIO POR SUDOR & EQUILIBRIO OSMÓTICO',
      'SYNC RUN RESILIENCY RATIO':
          'SINCRONIZAR RATIO DE RESILIENCIA DE CARRERA',
      'SYNCHRONIZACE:': 'SINCRONIZACIÓN:',
      'SYNCHRONIZOVAT GENOM': 'SINCRONIZAR GENOMA',
      'SYNERGIE +20%': 'SINERGIA +20%',
      'Saturace myoglobinu': 'Saturación de mioglobina',
      'Save changes': 'Guardar cambios',
      'Save habit': 'Guardar hábito',
      'Save surface preset': 'Guardar preajuste de superficie',
      'Save today\\\'s check-in': 'Guardar el check-in de hoy',
      'Scenario Planner': 'Planificador de escenarios',
      'Season Progress': 'Progreso de temporada',
      'Section': 'Sección',
      'See when a change starts working, not just whether it sounds smart.':
          'Observa cuándo un cambio empieza a funcionar, no solo si suena inteligente.',
      'See which blocks are productive fatigue and which are just nervous-system expense.':
          'Mira qué bloques son fatiga productiva y cuáles solo desgastan el sistema nervioso.',
      'Sektor A: Vstup': 'Sector A: Entrada',
      'Send to calendar': 'Enviar al calendario',
      'Send to creator mode': 'Enviar al modo creador',
      'Set the direction once so the app can feel like a daily athlete system instead of a generic dashboard.':
          'Define la dirección una sola vez para que la app se sienta como un sistema diario de atleta y no como un panel genérico.',
      'Seznam.cz': 'Seznam.cz',
      'Share athlete card': 'Compartir tarjeta del atleta',
      'Share customized PNG': 'Compartir PNG personalizado',
      'Show how much real recovery room the day still has left.':
          'Muestra cuánto margen real de recuperación le queda al día.',
      'Show how tight the safe decision boundary really is.':
          'Muestra lo estrecho que es en realidad el margen de decisión seguro.',
      'Show when confidence is likely to come back, not just what to do next.':
          'Muestra cuándo es probable que vuelva la confianza, no solo qué hacer a continuación.',
      'Show where the day is worth spending strain and where it is too expensive.':
          'Mostrar en qué momentos del día merece la pena gastar carga y en cuáles resulta demasiado caro.',
      'Show why the chosen move beat the next-best path.':
          'Muestra por qué la jugada elegida superó a la segunda mejor opción.',
      'Simulate DB Outage (Degraded Mode)':
          'Simular caída de la BD (modo degradado)',
      'Sleep Command Center': 'Sueño y recuperación',
      'Sleep & Circadian Rhythm': 'Sueño y ritmo circadiano',
      'Sleep Architecture': 'Arquitectura del sueño',
      'Biomarkers & Lab Records': 'Biomarcadores y registros de laboratorio',
      'Health Records': 'Registros de salud',
      'Starter Lab Panels': 'Paneles de laboratorio iniciales',
      'Priority Biomarkers': 'Biomarcadores prioritarios',
      'Biomarker Trends': 'Tendencias de biomarcadores',
      'Circadian Wake Anchor': 'Ancla circadiana de despertar',
      'Sleep Metrics': 'Métricas del sueño',
      'Sleep Schedule': 'Horario de sueño',
      'Recovery Insights': 'Análisis de recuperación',
      'Training Focus': 'Enfoque de entrenamiento',
      'PLANNED SESSIONS': 'SESIONES PLANIFICADAS',
      'ACTIVE DAYS': 'DÍAS ACTIVOS',
      'Sleep should protect tomorrow, not just explain yesterday.':
          'El sueño debe proteger el mañana, no solo explicar el ayer.',
      'Smart Wake Flexibility': 'Flexibilidad del despertar inteligente',
      'Social signal that actually improves behaviour.':
          'Una señal social que de verdad mejora el comportamiento.',
      'Some command layers are temporarily unavailable, so the deck is showing the most reliable surfaces first.':
          'Algunas capas de mando no están disponibles temporalmente, así que el panel muestra primero las secciones más fiables.',
      'Sponsor contract has ended — find a new deal!':
          'El contrato de patrocinio ha terminado — ¡busca un nuevo acuerdo!',
      'Sports Intelligence': 'Inteligencia deportiva',
      'Sports Scientist': 'Científico deportivo',
      'Stable': 'Estable',
      'Start My Athlete System': 'Iniciar mi sistema de atleta',
      'Stats History': 'Historial de estadísticas',
      'Stats should read like a live performance identity, not a debug panel. This is the shape of the athlete your real training is feeding into.':
          'Las estadísticas deben leerse como una identidad de rendimiento viva, no como un panel de depuración. Esta es la forma del atleta a la que alimenta tu entrenamiento real.',
      'Story Export': 'Exportar a historia',
      'Strain Spend Map': 'Mapa de gasto de carga',
      'Strava App (Telefon GPS)': 'App Strava (GPS del teléfono)',
      'Streak': 'Racha',
      'Stress Cost Allocator': 'Asignador del coste del estrés',
      'Stryd Footpod (Akcelerometr)': 'Stryd Footpod (acelerómetro)',
      'Submit to review inbox': 'Enviar a la bandeja de revisión',
      'Suggested ticket': 'Ticket sugerido',
      'Support signals': 'Señales de apoyo',
      'Surface payload bridge': 'Mostrar el puente de payload',
      'Surfaces that show the right thing first.':
          'Superficies que muestran primero lo importante.',
      'Swipe through the workouts the coach thinks matter most right now.':
          'Desliza por los entrenamientos que el entrenador considera más importantes ahora mismo.',
      'Symptomy a pocity': 'Síntomas y sensaciones',
      'Synchronizace Live Activity s OS...':
          'Sincronizando Live Activity con el OS...',
      'Syndicate Domination': 'Dominación del sindicato',
      'TEAM RECORD': 'RÉCORD DEL EQUIPO',
      'TENASCIN-C / FN:': 'TENASCINA-C / FN:',
      'TITIN TUHOST (k):': 'RIGIDEZ DE LA TITINA (k):',
      'TOTAL TIME': 'TIEMPO TOTAL',
      'TRANSKRIPTY': 'TRANSCRIPCIONES',
      'TRANSVERSUS TENZE:': 'TENSIÓN DEL TRANSVERSO:',
      'TREND GLYKEMIE': 'TENDENCIA DE GLUCEMIA',
      'TROPONIN-C VAZBA:': 'UNIÓN A TROPONINA C:',
      'TYP DOPADU (VOLBA PRO SIMULACI):':
          'TIPO DE IMPACTO (SELECCIÓN PARA LA SIMULACIÓN):',
      'Talent Trees': 'Árboles de talento',
      'Tap any floating screen node above to preview details.':
          'Toca cualquier nodo de pantalla flotante de arriba para ver los detalles.',
      'Tap anywhere to dismiss': 'Toca en cualquier parte para cerrar',
      'Target': 'Objetivo',
      'Test your versatility in the ultimate track & field multi-event competition.':
          'Pon a prueba tu versatilidad en la máxima competición de pruebas combinadas de atletismo.',
      'The Wake Anchor acts as a circadian rhythm stabilizer. By setting a fixed wake-up anchor, you align your body\\\'s biological clock, which stabilizes melatonin release, makes sleep onset easier, and increases sleep efficiency.':
          'El Wake Anchor actúa como estabilizador del ritmo circadiano. Al fijar una hora de despertar constante, alineas tu reloj biológico, lo que estabiliza la liberación de melatonina, facilita conciliar el sueño y aumenta la eficiencia del sueño.',
      'The academy should turn technique, pacing, fuel timing and recovery into repeatable defaults, not passive reading.':
          'La academia debe convertir la técnica, el ritmo, el momento de la ingesta y la recuperación en rutinas repetibles, no en lectura pasiva.',
      'The companion should keep the last days before the race tight: fewer tabs, clearer cues, and one calmer path into execution.':
          'El acompañante debe mantener apretados los últimos días antes de la carrera: menos pestañas, señales más claras y un camino más tranquilo hacia la ejecución.',
      'The following features have recorded 0 events and can be pruned or prioritized for retention campaigns:':
          'Las siguientes funciones han registrado 0 eventos y pueden eliminarse o priorizarse para campañas de retención:',
      'The goal is not more cards. The goal is one readable season arc: target, load, recovery windows and the next pressure point.':
          'El objetivo no son más tarjetas. El objetivo es un arco de temporada legible: objetivo, carga, ventanas de recuperación y el siguiente punto de presión.',
      'The same improved engine as in activities, but reading your full profile history.':
          'El mismo motor mejorado que en las actividades, pero leyendo todo el historial de tu perfil.',
      'This center should tell you what to do next, not just describe your state.':
          'Este centro debe decirte qué hacer a continuación, no solo describir tu estado.',
      'This command layer is intentionally short-form: the resource should be something you can actually use today, not something that lives in backlog guilt.':
          'Esta capa de mando es corta a propósito: el recurso debe ser algo que puedas usar hoy mismo, no algo que se quede en el backlog dándote mala conciencia.',
      'This hub is stronger than a normal badge page because it shows active runway, momentum, and the next unlock path across training, nutrition, and habits at the same time.':
          'Este centro es más potente que una página de insignias normal porque muestra a la vez el margen activo, el impulso y la siguiente ruta de desbloqueo en entrenamiento, nutrición y hábitos.',
      'This layer makes your app feel coached without paying for AI: daily control, weekly consistency, recovery friction, and behavioural follow-through in one place.':
          'Esta capa hace que tu app se sienta entrenada sin pagar por AI: control diario, constancia semanal, fricción de recuperación y seguimiento del comportamiento en un solo lugar.',
      'This screen turns raw health-store samples into recovery context, hidden load, and trend structure instead of isolated numbers.':
          'Esta pantalla convierte las muestras brutas del health store en contexto de recuperación, carga oculta y estructura de tendencia, en lugar de números aislados.',
      'Ticket board': 'Tablero de tickets',
      'Time': 'Tiempo',
      'Timeline': 'Cronología',
      'Today': 'Hoy',
      'Today\\\'s operating habits': 'Hábitos operativos de hoy',
      'Toggles client-side and server-side fallback resilience mechanisms.':
          'Activa o desactiva los mecanismos de resiliencia de reserva del cliente y del servidor.',
      'Tracked meet lanes': 'Calles de competición registradas',
      'Training rhythm': 'Ritmo de entrenamiento',
      'Translace myofibril': 'Traducción de miofibrillas',
      'Trust Arbitration': 'Arbitraje de confianza',
      'Turn replay into defaults, not just hindsight.':
          'Convierte la repetición en ajustes por defecto, no solo en una mirada retrospectiva.',
      'Turn thin evidence into a safe operating mode, not confused hesitation.':
          'Convierte la evidencia débil en un modo de funcionamiento seguro, no en dudas confusas.',
      'UNUSED FEATURES (PRUNING OPPORTUNITIES)':
          'FUNCIONES SIN USO (OPORTUNIDADES DE PODA)',
      'UPGRADOVAT': 'MEJORAR',
      'Unfollow': 'Dejar de seguir',
      'Use this as a runway, not a second brain. The goal is to reduce friction before the race, not create more browsing.':
          'Úsalo como pista de despegue, no como segundo cerebro. El objetivo es reducir la fricción antes de la carrera, no generar más navegación.',
      'VAGUS RESET COMPLETED': 'REINICIO VAGAL COMPLETADO',
      'VDOT RACE PREDICTOR & ENVIRONMENTAL SHIFT':
          'PREDICTOR DE CARRERA VDOT Y CORRECCIÓN AMBIENTAL',
      'VE SLOTU': 'EN LA RANURA',
      'VEGF-A SIGNALIZACE:': 'SEÑALIZACIÓN DE VEGF-A:',
      'VENTILACE O2 (VO2 EKIV.)': 'VENTILACIÓN O2 (EQUIV. VO2)',
      'VIZUALIZACE ANATOMIE': 'VISUALIZACIÓN DE LA ANATOMÍA',
      'VO2 Max & Aerobic Threshold': 'VO2 Max & umbral aeróbico',
      'VSTOUPIT DO CYBER-RPG NEXUS': 'ENTRAR EN EL CYBER-RPG NEXUS',
      'VSTOUPIT DO KRUHU': 'ENTRAR EN EL CÍRCULO',
      'VSTOUPIT DO RAYDU': 'ENTRAR EN EL RAYD',
      'OTEVŘÍT SQUAD ROSTER': 'ABRIR ROSTER DE ESCUADRÓN',
      'SPUSTIT ŠTAFETU': 'INICIAR RELEVOS',
      'SPUSTIT VÍCEBOJ': 'INICIAR PRUEBAS COMBINADAS',
      'CO-OP CECHOVNÍ RAIDs & SOUBOJE':
          'RAIDS Y COMBATES COOPERATIVOS DEL GREMIO',
      'AKTIVNÍ VÍKENDOVÝ BOSS': 'JEFE DE FIN DE SEMANA ACTIVO',
      'ÚTOČIT (1 km = 10 dmg)': 'ATACAR (1 km = 10 dmg)',
      'PŘÍSPĚVKY CECHU': 'CONTRIBUCIONES DEL GREMIO',
      'CECHOVNÍ VÁLKA (LIVE)': 'GUERRA DE GREMIOS (EN VIVO)',
      'Aktivní': 'Activo',
      'Neaktivní': 'Inactivo',
      'Skóre': 'Puntuación',
      'Kapitán': 'Capitán',
      'Vyzyvatel': 'Aspirante',
      'Pacemaker': 'Liebre (Pacemaker)',
      'Ultra Runner': 'Corredor Ultra',
      'Sprinter': 'Velocista',
      'TÝMOVÝ SQUAD ROSTER': 'ROSTER DEL ESCUADRÓN',
      'PRÁVĚ BĚŽÍ': 'CORRIENDO AHORA',
      'Naposledy aktivní': 'Última vez activo',
      'Super poježdění, počasí vyšlo perfektně!':
          '¡Gran rodaje, el clima estuvo perfecto!',
      'Zítra dlouhý běh, kdo se přidá?': '¿Mañana tirada larga, quién se une?',
      'Super running! 👍': '¡Gran carrera! 👍',
      'DAILY': 'DIARIO',
      'WEEKLY': 'SEMANAL',
      'Daily {completed}/{total}': 'Diario {completed}/{total}',
      'Weekly {completed}/{total}': 'Semanal {completed}/{total}',
      '{count} to claim': '{count} por reclamar',
      'Reset in {h}h {m}m': 'Se reinicia en {h}h {m}m',
      'Reset in {days} days': 'Se reinicia en {days} días',
      'Hold race-ready body': 'Mantén el cuerpo listo para competir',
      'Keep the fans moving': 'Mantén a los fans en movimiento',
      'Complete the weekly block': 'Completa el bloque semanal',
      'Take first podium': 'Consigue el primer podio',
      'Secure podiums': 'Asegura puestos de podio',
      'Reach prestige checkpoint': 'Alcanza el punto de control de prestigio',
      'CAREER HONORS': 'HONORES DE CARRERA',
      'LEGENDARY': 'LEGENDARIO',
      'EPIC': 'ÉPICO',
      'RARE': 'RARO',
      'COMMON': 'COMÚN',
      'RACING': 'CARRERAS',
      'MILESTONES': 'HITOS',
      'PROGRESS': 'PROGRESO',
      'Unlocked: {date}': 'Desbloqueado: {date}',
      'NOT YET UNLOCKED': 'AÚN NO DESBLOQUEADO',
      'SEASON': 'TEMPORADA',
      'COMMUNITY': 'COMUNIDAD',
      'COMPLETED': 'COMPLETADO',
      'VYMAZAT': 'BORRAR',
      'Ventilace 110 L/min': 'Ventilación 110 L/min',
      'Version': 'Versión',
      'View details': 'Ver detalles',
      'Voda (ml):': 'Agua (ml):',
      'Vyberte konverzaci...': 'Elige una conversación...',
      'WEEKLY BIOMETRICAL AURA CREATOR (WRAPPED)':
          'CREADOR SEMANAL DE AURA BIOMÉTRICA (WRAPPED)',
      'WEEKLY GUILD RAID BOSS ARENA':
          'ARENA SEMANAL DEL JEFE DE INCURSIÓN DEL GREMIO',
      'WELCOME BACK': 'BIENVENIDO DE NUEVO',
      'WOLFFOVA REMODELACE:': 'REMODELACIÓN DE WOLFF:',
      'WORLD RECORD': 'RÉCORD MUNDIAL',
      'Waiting for live HTTP requests to populate latency metrics...':
          'Esperando peticiones HTTP en vivo para rellenar las métricas de latencia...',
      'Wake Anchor & Circadian Stability':
          'Ancla de despertar y estabilidad circadiana',
      'Wake Anchor Time': 'Hora ancla de despertar',
      'Wake first': 'Despertarse primero',
      'Watch': 'Vigilar',
      'Watchlist carry': 'Traspaso de la lista de seguimiento',
      'Weekly Autopilot': 'Autopiloto semanal',
      'Weekly OS': 'OS semanal',
      'Welcome back,': 'Bienvenido de nuevo,',
      'Welcome to RUNCYRA': 'Bienvenido a RUNCYRA',
      'What happens next': 'Qué pasa después',
      'Whole recipe': 'Receta entera',
      'Why the center says this': 'Por qué el centro dice esto',
      'Why this profile matters': 'Por qué importa este perfil',
      'Widget Studio': 'Estudio de widgets',
      'YOUR PROFILE': 'TU PERFIL',
      'You can compete in other events too, but your focus event gives +20% XP and faster stat growth.':
          'También puedes competir en otras pruebas, pero tu prueba principal da +20% de XP y un crecimiento de estadísticas más rápido.',
      'Your adaptive dashboard': 'Tu panel adaptativo',
      'Your biology finally has a command layer.':
          'Tu biología por fin tiene una capa de mando.',
      'Your name will appear in race broadcasts, leaderboards, and sponsor deals.':
          'Tu nombre aparecerá en las retransmisiones de carreras, las clasificaciones y los contratos de patrocinio.',
      'ZAPNOUT': 'ACTIVAR',
      'ZASTAVIT RESET TRENINK': 'PARAR RESET ENTRENAMIENTO',
      'Zen Coach': 'Coach zen',
      'Zkusit znovu': 'Intentar de nuevo',
      'Zone': 'Zona',
      'days': 'días',
      'mOsm / kg H2O': 'mOsm / kg H2O',
      'mTORC1 FOSFORYLACE:': 'FOSFORILACIÓN DE mTORC1:',
      'min/km': 'min/km',
      'ml / kg / min': 'ml / kg / min',
      'mmol/L (Sarkoplazma)': 'mmol/L (Sarcoplasma)',
      'rDNA BIOGENEZE:': 'BIOGÉNESIS rDNA:',
      'ΔP = -3.5 mmHg': 'ΔP = -3.5 mmHg',
      '👹 LACTIC OVERLORD (LVL 3)': '👹 SEÑOR DEL LACTATO (LVL 3)',
      '🧬 BIOMECHANIKA': '🧬 BIOMECÁNICA',
      'Build your\nnutrition system': 'Construye tu\nsistema de nutrición',
      'The Wake Anchor acts as a circadian rhythm stabilizer. By setting a fixed wake-up anchor, you align your body\'s biological clock, which stabilizes melatonin release, makes sleep onset easier, and increases sleep efficiency.':
          'El Ancla de Despertar estabiliza el ritmo circadiano. Con una hora fija de despertar alineas tu reloj biológico, lo que estabiliza la liberación de melatonina, facilita conciliar el sueño y aumenta la eficiencia del descanso.',
      'You have the right to:\n\n• Access your personal data\n• Correct inaccurate data\n• Delete your account and data\n• Export your data in a portable format\n• Opt out of certain data collection\n\nTo exercise these rights, please contact us through the app.':
          'Tienes derecho a:\n\n• Acceder a tus datos personales\n• Corregir datos inexactos\n• Eliminar tu cuenta y tus datos\n• Exportar tus datos en un formato portable\n• Rechazar cierta recopilación de datos\n\nPara ejercer estos derechos, contáctanos a través de la app.',
      'Explore the architecture and dependencies of Runcyra\'s 112+ modules.':
          'Explora la arquitectura y las dependencias de los más de 112 módulos de Runcyra.',
      'The game becomes stickier when today\'s season objectives are explicit instead of hidden inside scattered numbers.':
          'El juego engancha más cuando los objetivos de temporada de hoy están a la vista y no escondidos entre cifras dispersas.',
      'Your data is stored securely using industry-standard encryption. We use AWS Serverless as our backend service provider, which maintains appropriate security certifications and protocols.\n\nYou can export or delete your data at any time through the app settings.':
          'Tus datos se almacenan de forma segura con cifrado estándar del sector. Usamos AWS Serverless como proveedor de backend, que mantiene las certificaciones y los protocolos de seguridad adecuados.\n\nPuedes exportar o eliminar tus datos cuando quieras desde los ajustes de la app.',
      'Here\'s what happened': 'Esto es lo que pasó',
      'This section hit a snag.\nTry again in a moment.':
          'Esta sección falló.\nInténtalo de nuevo en un momento.',
      'LET\'S GO': 'VAMOS',
      'To use certain features of the App, you may need to create an account. You are responsible for:\n\n• Maintaining the confidentiality of your login credentials\n• All activities that occur under your account\n• Notifying us immediately of any unauthorized use\n\nWe reserve the right to suspend or terminate accounts that violate these terms.':
          'Para usar ciertas funciones de la App puede que necesites crear una cuenta. Eres responsable de:\n\n• Mantener la confidencialidad de tus credenciales\n• Toda actividad que ocurra en tu cuenta\n• Avisarnos de inmediato de cualquier uso no autorizado\n\nNos reservamos el derecho de suspender o cerrar cuentas que incumplan estos términos.',
      'Open the lab and health vault so recovery decisions can lean on longer-horizon biological context, not only today\'s live device signals.':
          'Abre el laboratorio y la bóveda de salud para que las decisiones de recuperación se apoyen en un contexto biológico de mayor horizonte, no solo en las señales en vivo de hoy.',
      'Today\'s operating habits': 'Hábitos operativos de hoy',
      'Save today\'s check-in': 'Guardar el check-in de hoy',
      'We collect information you provide directly to us, such as:\n\n• Account information (name, email, profile picture)\n• Training data (activities, routes, heart rate, pace, elevation)\n• Equipment information (shoes, bikes)\n• Personal records and achievements\n\nWe also collect data from connected services like Strava, including your activities and performance metrics.':
          'Recopilamos la información que nos das directamente, por ejemplo:\n\n• Datos de la cuenta (nombre, correo, foto de perfil)\n• Datos de entrenamiento (actividades, rutas, frecuencia cardíaca, ritmo, desnivel)\n• Datos del equipamiento (zapatillas, bicicletas)\n• Récords personales y logros\n\nTambién recopilamos datos de servicios conectados como Strava, incluidas tus actividades y métricas de rendimiento.',
      'Simulate Tomorrow\'s Workout': 'Simular el entrenamiento de mañana',
      'We use the information we collect to:\n\n• Provide, maintain, and improve our services\n• Track your training progress and performance\n• Calculate training zones, streaks, and achievements\n• Sync data with connected third-party services\n• Send you notifications about your training\n• Ensure data accuracy and security':
          'Usamos la información que recopilamos para:\n\n• Prestar, mantener y mejorar nuestros servicios\n• Seguir tu progreso y rendimiento en el entrenamiento\n• Calcular zonas de entrenamiento, rachas y logros\n• Sincronizar datos con servicios de terceros conectados\n• Enviarte notificaciones sobre tu entrenamiento\n• Garantizar la precisión y la seguridad de los datos',
      'The App provides fitness tracking and analytics tools. While we strive to ensure data accuracy, we cannot guarantee the precision of all measurements (heart rate, pace, distance, elevation, etc.). Use the data as a reference tool, not as medical or professional advice.\n\nConsult with qualified professionals for training programs, health assessments, or any medical concerns.':
          'La App ofrece herramientas de seguimiento y análisis de la forma física. Aunque procuramos que los datos sean exactos, no podemos garantizar la precisión de todas las mediciones (frecuencia cardíaca, ritmo, distancia, desnivel, etc.). Usa los datos como referencia, no como consejo médico o profesional.\n\nConsulta a profesionales cualificados para planes de entrenamiento, evaluaciones de salud o cualquier problema médico.',
      'You agree to use the App only for lawful purposes and in accordance with these Terms. You shall not:\n\n• Use the App in any way that violates applicable laws\n• Attempt to gain unauthorized access to any systems\n• Interfere with or disrupt the App or servers\n• Transmit any harmful code or malicious content\n• Impersonate any person or entity':
          'Aceptas usar la App solo con fines lícitos y conforme a estos Términos. No debes:\n\n• Usar la App de forma que infrinja las leyes aplicables\n• Intentar acceder sin autorización a ningún sistema\n• Interferir con la App o los servidores ni perturbarlos\n• Transmitir código dañino o contenido malicioso\n• Suplantar a ninguna persona o entidad',
      'Apply & Replan': 'Aplicar y replanificar',
      'COACH ENGINE': 'MOTOR DEL ENTRENADOR',
      'CONFIDENCE: 94%': 'CONFIANZA: 94 %',
      'Calculate': 'Calcular',
      'Coaching Profile & Context': 'Perfil de entrenamiento y contexto',
      'Coaching Profile updated & synced. Plan is recalculating!':
          '¡Perfil de entrenamiento actualizado y sincronizado! El plan se está recalculando.',
      'Edit Pace Zones': 'Editar zonas de ritmo',
      'FINISHED': 'TERMINADO',
      'FRESHNESS: LIVE': 'FRESCURA: EN VIVO',
      'Launch Module Now': 'Iniciar módulo ahora',
      'Loading live secondary cues...':
          'Cargando señales secundarias en vivo...',
      'Max (slower)': 'Máx (más lento)',
      'Min (faster)': 'Mín (más rápido)',
      'No matching actions or screens found.':
          'No se encontraron acciones ni pantallas coincidentes.',
      'No matching modules found.': 'No se encontraron módulos coincidentes.',
      'No modules found matching filters.':
          'Ningún módulo coincide con los filtros.',
      'Open achievements': 'Abrir logros',
      'Open athletics board': 'Abrir el tablero de atletismo',
      'Open career': 'Abrir la carrera',
      'Open custom food': 'Abrir alimento personalizado',
      'Open event hub': 'Abrir el centro de eventos',
      'Open game challenges': 'Abrir los retos del juego',
      'Open game stats': 'Abrir las estadísticas del juego',
      'Open live record': 'Abrir el registro en vivo',
      'Open manual session': 'Abrir sesión manual',
      'Open meet lobby': 'Abrir la sala del mitin',
      'Open meet radar': 'Abrir el radar de mítines',
      'Open physio rehab': 'Abrir fisio y rehabilitación',
      'Open plan export': 'Abrir la exportación del plan',
      'Open post-session story': 'Abrir la historia posterior a la sesión',
      'Open race companion': 'Abrir el compañero de carrera',
      'Open recipe builder': 'Abrir el creador de recetas',
      'Open rhythm runner': 'Abrir Rhythm Runner',
      'Open social feed': 'Abrir el feed social',
      'Open sponsor': 'Abrir el patrocinador',
      'Open streak meaning': 'Abrir el significado de la racha',
      'Open talent tree': 'Abrir el árbol de talentos',
      'Open training calendar': 'Abrir el calendario de entrenamiento',
      'Open training plan': 'Abrir el plan de entrenamiento',
      'Open wellness detail': 'Abrir el detalle de bienestar',
      'Pinned screen to top': 'Pantalla fijada arriba',
      'Recent activity data is loading...':
          'Cargando los datos de actividad recientes...',
      'Scientific Labs': 'Laboratorios científicos',
      'Search modules...': 'Buscar módulos...',
      'Diagnostics': 'Diagnósticos',
      'Neuro & Cog': 'Neuro y cognición',
      'Biometrics': 'Biometría',
      'Physics & Gear': 'Física y equipamiento',
      'Error loading athlete': 'Error al cargar el atleta',
      'Search...': 'Buscar...',
      'System Health & Diagnostics': 'Estado del sistema y diagnóstico',
      'Training zones': 'Zonas de entrenamiento',
      'Unpinned screen': 'Pantalla desfijada',
      'Visual Sitemap Explorer': 'Explorador visual del mapa del sitio',
      // Interpolated templates: trWith / trPlural placeholders, not
      // Dart interpolation — see TranslatableString.trWith.
      '+{amount} XP earned from a rewarded ad':
          '+{amount} XP obtenidos por un anuncio recompensado',
      'Add to {meal}': 'Añadir a: {meal}',
      'Add {discipline} Record': 'Añadir récord de {discipline}',
      'Are you sure you want to retire "{item}"?':
          '¿Seguro que quieres retirar "{item}"?',
      'Athlete watchlist quick action failed: {error}':
          'La acción rápida de la lista de atletas ha fallado: {error}',
      'Cloud keys: {keys}': 'Claves en la nube: {keys}',
      'Cloud updated: {date}': 'Nube actualizada: {date}',
      'Coach command failed: {error}':
          'El comando del entrenador falló: {error}',
      'Combo: x{count}': 'Combo: x{count}',
      'Contains {discipline}': 'Incluye {discipline}',
      'Creator export failed: {error}': 'Error al exportar el creador: {error}',
      'Current: {kcal} kcal': 'Actual: {kcal} kcal',
      'Current: {phase}': 'Actual: {phase}',
      'Decision for {date}. The coach is combining training data with your readiness check-in.':
          'Decisión para {date}. El entrenador combina los datos de entrenamiento con tu check-in de preparación.',
      'Delete "{performance}" from {discipline}?':
          '¿Eliminar «{performance}» de {discipline}?',
      'Diagnostics error: {error}': 'Error de diagnóstico: {error}',
      'Edit {discipline} Record': 'Editar récord: {discipline}',
      'Edit {food}': 'Editar {food}',
      'Error getting location: {error}':
          'Error al obtener la ubicación: {error}',
      'Error loading data: {error}': 'Error al cargar los datos: {error}',
      'Event hub quick action failed: {error}':
          'La acción rápida del centro de eventos falló: {error}',
      'Fantasy quick action failed: {error}':
          'La acción rápida de fantasy ha fallado: {error}',
      'First watch bonus unlocked: +{amount} XP. That was the premium day-1 reward.':
          'Bono por la primera visualización desbloqueado: +{amount} XP. Esa fue la recompensa premium del día 1.',
      'From Level {from} to Level {to}': 'Del nivel {from} al nivel {to}',
      'GPS Art: {mode}': 'Arte GPS: {mode}',
      'Goal: {target}g': 'Objetivo: {target}g',
      'Google sign-in failed: {error}':
          'Error al iniciar sesión con Google: {error}',
      'Hydration quick add failed: {error}':
          'Error al añadir hidratación rápida: {error}',
      'Import failed: {error}': 'Error al importar: {error}',
      'Imported {n} activity|Imported {n} activities|Imported {n} activities':
          '{n} actividad importada|{n} actividades importadas|{n} actividades importadas',
      'LIVE REMINDER: {meet}': 'RECORDATORIO EN DIRECTO: {meet}',
      'Last successful sync: {date}': 'Última sincronización correcta: {date}',
      'Last sync attempt: {time}': 'Último intento de sincronización: {time}',
      'Last sync error: {error}': 'Error de la última sincronización: {error}',
      'Level {level} • {rank}': 'Nivel {level} • {rank}',
      'Loading {stadium}': 'Cargando {stadium}',
      'Logged {amount} ml hydration into Today.':
          'Registrados {amount} ml de hidratación en Hoy.',
      'Low {low}%  •  Moderate {moderate}%  •  High {high}%':
          'Baja {low}%  •  Moderada {moderate}%  •  Alta {high}%',
      'Member since {date}': 'Miembro desde {date}',
      'Mission forge failed: {error}': 'Error al forjar la misión: {error}',
      'Most neglected right now: {discipline}.':
          'La más descuidada ahora mismo: {discipline}.',
      'New {imported} • Replaced {replaced} • Upgraded {upgraded} • Removed {removed}':
          'Nuevos {imported} • Reemplazados {replaced} • Mejorados {upgraded} • Eliminados {removed}',
      'Nutrients per {amount}{unit}': 'Nutrientes por {amount}{unit}',
      'Open conquest map • {reset}': 'Abrir el mapa de conquista • {reset}',
      'Place #{place} • {event}': 'Puesto #{place} • {event}',
      'Quick add as {category} even if the exact database item is missing.':
          'Añádelo rápido como {category} aunque falte el elemento exacto en la base de datos.',
      'Reset in {time}': 'Reinicio en {time}',
      'Scanned item looks like {scanned}, but you are in {category}.':
          'El artículo escaneado parece {scanned}, pero estás en {category}.',
      'Selected reward slot {slot}': 'Ranura de recompensa seleccionada {slot}',
      'Show only matches for: {discipline}':
          'Mostrar solo competiciones para: {discipline}',
      'Started {time}': 'Iniciado {time}',
      'Starts today at {time} in {venue}':
          'Empieza hoy a las {time} en {venue}',
      'Story export failed: {error}':
          'La exportación de la story ha fallado: {error}',
      'Success: {definition}': 'Éxito: {definition}',
      'Supplement quick action failed: {error}':
          'La acción rápida del suplemento ha fallado: {error}',
      'Sync done: {imported} new, {replaced} replaced, {upgraded} upgraded, {skipped} skipped, {duplicates} duplicates removed.':
          'Sincronización completada: {imported} nuevas, {replaced} reemplazadas, {upgraded} mejoradas, {skipped} omitidas, {duplicates} duplicados eliminados.',
      'Sync failed: {error}': 'La sincronización ha fallado: {error}',
      'TOP RESULTS: {discipline}': 'MEJORES RESULTADOS: {discipline}',
      'This barcode is not in the nutrition database yet. You can still use it as a scanned {category} and log it immediately.':
          'Este código de barras aún no está en la base de datos nutricional. Aun así puedes usarlo como un elemento escaneado del tipo {category} y registrarlo al instante.',
      'This estimate watches the activities you already have and every new one you add, but it currently needs steady running sessions with distance and time to calculate a reliable VO2max trend. Filtered activities in view: {count}.':
          'Esta estimación tiene en cuenta las actividades que ya tienes y cada nueva que añadas, pero por ahora necesita sesiones de carrera constantes con distancia y tiempo para calcular una tendencia fiable de VO2max. Actividades filtradas en la vista: {count}.',
      'Trap: {trap}': 'Trampa: {trap}',
      'Travel days before race: {days}':
          'Días de viaje antes de la carrera: {days}',
      'You already earned {xp} XP today by supporting the game.':
          'Hoy ya has ganado {xp} XP apoyando el juego.',
      'Zone {zone}: {description}': 'Zona {zone}: {description}',
      '{amount} ml remaining to target': 'Faltan {amount} ml para el objetivo',
      '{athlete} already has enough live proof to turn progress into social output.':
          '{athlete} ya tiene suficientes pruebas en vivo para convertir el progreso en contenido social.',
      '{athlete} is one of the live names shaping the {discipline} story right now. This is exactly the kind of athletics signal worth tracking and sharing.':
          '{athlete} es uno de los nombres del momento que están dando forma a la historia de {discipline}. Justo el tipo de señal del atletismo que vale la pena seguir y compartir.',
      '{athlete} owns the current spotlight lead with {mark} from {venue}. Reopening this board should feel like checking a live athletics cover, not a static table.':
          '{athlete} lidera ahora mismo con {mark} ({venue}). Este tablero debería sentirse como una portada de atletismo en vivo, no como una tabla estática.',
      '{body}\\n\\nThis zone is available in safe mode while the advanced 3D world is being stabilized.':
          '{body}\\n\\nEsta zona está disponible en modo seguro mientras se estabiliza el mundo 3D avanzado.',
      '{claimed}/{total} claimed': '{claimed}/{total} reclamados',
      '{count} today': '{count} hoy',
      '{distance} km total': '{distance} km en total',
      '{name} Performance Lab': 'Laboratorio de rendimiento de {name}',
      '{n} active zone|{n} active zones|{n} active zones':
          '{n} zona activa|{n} zonas activas|{n} zonas activas',
      '{n} creator-ready surface|{n} creator-ready surfaces|{n} creator-ready surfaces':
          '{n} formato listo para creadores|{n} formatos listos para creadores|{n} formatos listos para creadores',
      '{n} day|{n} days|{n} days': '{n} día|{n} días|{n} días',
      '{n} discipline scheduled|{n} disciplines scheduled|{n} disciplines scheduled':
          '{n} disciplina programada|{n} disciplinas programadas|{n} disciplinas programadas',
      '{n} idea|{n} ideas|{n} ideas': '{n} idea|{n} ideas|{n} ideas',
      '{n} more capability is mapped in this domain.|{n} more capabilities are mapped in this domain.|{n} more capabilities are mapped in this domain.':
          'Hay {n} capacidad más asignada en este dominio.|Hay {n} capacidades más asignadas en este dominio.|Hay {n} capacidades más asignadas en este dominio.',
      '{n} pick|{n} picks|{n} picks':
          '{n} selección|{n} selecciones|{n} selecciones',
      '{n} roadmap capability|{n} roadmap capabilities|{n} roadmap capabilities':
          '{n} función de la hoja de ruta|{n} funciones de la hoja de ruta|{n} funciones de la hoja de ruta',
      '{n} saved story|{n} saved stories|{n} saved stories':
          '{n} artículo guardado|{n} artículos guardados|{n} artículos guardados',
      '{n} session|{n} sessions|{n} sessions':
          '{n} sesión|{n} sesiones|{n} sesiones',
      '{n} tracked athlete|{n} tracked athletes|{n} tracked athletes':
          '{n} atleta seguido|{n} atletas seguidos|{n} atletas seguidos',
      '{percent}% of calorie goal': '{percent} % del objetivo de calorías',
      '{performance} • Prestige {prestige} • Fans {fans}':
          '{performance} • Prestigio {prestige} • Fans {fans}',
      '{progress}/{target} progress': '{progress}/{target} de progreso',
      '{rival} sits {gap} with OVR {ovr} and {xp} XP. Close the gap by converting training sessions into race-ready output.':
          '{rival} está {gap} con OVR {ovr} y {xp} XP. Reduce la diferencia convirtiendo tus sesiones de entrenamiento en rendimiento listo para competir.',
      '{title} • {current}/{target} • {participants} athletes':
          '{title} • {current}/{target} • {participants} atletas',
      '{unlocked} / {total} badges unlocked':
          '{unlocked} / {total} insignias desbloqueadas',
      '{unlocked} / {total} unlocked': '{unlocked} / {total} desbloqueados',
      '{venue} • {surface} • travel {days} d':
          '{venue} • {surface} • viaje {days} d',
      '{zone} held {percentage}% of the session.':
          '{zone} ocupó el {percentage}% de la sesión.',
      '+{coins} coins/week · {bonus}% XP':
          '+{coins} monedas/semana · {bonus}% XP',
      '+{percent}% stres': '+{percent}% de estrés',
      '3D HOLOSCAN x{scale}': 'HOLOESCÁNER 3D x{scale}',
      'A deeper read of your last {n} day.|A deeper read of your last {n} days.|A deeper read of your last {n} days.':
          'Un análisis más profundo de tu último {n} día.|Un análisis más profundo de tus últimos {n} días.|Un análisis más profundo de tus últimos {n} días.',
      'Active clients: {count}': 'Clientes activos: {count}',
      'Add your own context for {day}.{month}.{year} so score changes make more sense later.':
          'Añade tu propio contexto para el {day}.{month}.{year} para que los cambios de puntuación tengan más sentido después.',
      'BPM SPEED: x{multiplier}': 'VELOCIDAD BPM: x{multiplier}',
      'COLLECTION {name}': 'COLECCIÓN {name}',
      'Calibrating... {percent}%': 'Calibrando... {percent}%',
      'Cyberspace Binaural Rhythm - {genre}':
          'Ritmo binaural Cyberspace - {genre}',
      'DELTA WAVES: {amp} %': 'ONDAS DELTA: {amp} %',
      'DNA Metylace (Me): {value}%': 'Metilación del ADN (Me): {value}%',
      'EXPORTUJI BIOMETRICKOU AURU: {percent}%':
          'EXPORTANDO AURA BIOMÉTRICA: {percent}%',
      'Exchange {leg} / {total}': 'Relevo {leg} / {total}',
      'FIDELITY INDEX: {value}%': 'ÍNDICE DE FIDELIDAD: {value}%',
      'GPS Route Attached: {distance} km, +{elevation} m elevation gain!':
          'Ruta GPS adjuntada: {distance} km, +{elevation} m de desnivel positivo!',
      'Hlasitost TTS asistenta: {volume}%':
          'Volumen del asistente TTS: {volume}%',
      'INDEX: {value}': 'ÍNDICE: {value}',
      'Latest {latest} • best window {window}':
          'Último {latest} • mejor rango {window}',
      'Load: {load}': 'Carga: {load}',
      'MATCHED @ {bpm} BPM': 'SINCRONIZADO @ {bpm} BPM',
      'MENTAL STAMINA: {percent}%': 'RESISTENCIA MENTAL: {percent}%',
      'Monthly value: {amount}': 'Valor mensual: {amount}',
      'Moving time: {duration}': 'Tiempo en movimiento: {duration}',
      'Next: {meet}': 'Siguiente: {meet}',
      'OSMOLALITA: {value} mOsm/kg': 'OSMOLALIDAD: {value} mOsm/kg',
      'Official timing cross-validation verified place {place} at exactly {time} seconds.':
          'El cronometraje oficial verificó el puesto {place} en exactamente {time} segundos.',
      'Planned TSS: {tss}': 'TSS planificado: {tss}',
      'RENDERING OVERLAY: {percent}%': 'RENDERIZANDO OVERLAY: {percent}%',
      'Receptor: {percent} %': 'Receptor: {percent} %',
      'Rychlost RNA-Pol II: {speed}x': 'Velocidad de la ARN-Pol II: {speed}x',
      'Season {season} · Week {week}': 'Temporada {season} · semana {week}',
      'Season {season} · Week {week}/{total}':
          'Temporada {season} · semana {week}/{total}',
      'Sektor padne za: {n} sekundu!|Sektor padne za: {n} sekundy!|Sektor padne za: {n} sekund!':
          '¡El sector cae en {n} segundo!|¡El sector cae en {n} segundos!|¡El sector cae en {n} segundos!',
      'Still missing: {signals}': 'Todavía falta: {signals}',
      'TARGET PACE: {pace} min/km': 'RITMO OBJETIVO: {pace} min/km',
      'TOTAL: {hours} HRS': 'TOTAL: {hours} H',
      'Target count: {count}': 'Recuento objetivo: {count}',
      'Tomorrow: CTL {ctl} · ATL {atl} · TSB {tsb}{acwr}':
          'Mañana: CTL {ctl} · ATL {atl} · TSB {tsb}{acwr}',
      'Transkripce {gene}: {rate} tx/sec':
          'Transcripción {gene}: {rate} tx/sec',
      'UV index: {value}': 'Índice UV: {value}',
      'VIRAL MOMENT: {reason}': 'MOMENTO VIRAL: {reason}',
      'Vliv frakce: {faction}': 'Influencia de facción: {faction}',
      'Vulnerability: {risk}%': 'Vulnerabilidad: {risk}%',
      'You are aligned as a {type} athlete today. Training stability is your core asset.':
          'Hoy estás alineado como atleta de tipo {type}. La estabilidad del entrenamiento es tu principal activo.',
      '{angle}° pitch': '{angle}° inclinación',
      '{base} base • {weighted} weighted': '{base} base • {weighted} ponderado',
      '{base}/100 base -> {weighted}/100 weighted':
          '{base}/100 base -> {weighted}/100 ponderado',
      '{challenge} claimed! +{xp} XP  +{coins}🪙':
          '¡{challenge} reclamado! +{xp} XP  +{coins}🪙',
      '{count} active clients · {focus}': 'Clientes activos: {count} · {focus}',
      '{count} clients · {revenue}/mo': 'Clientes: {count} · {revenue}/mes',
      '{count} samples • last seen {lastSeen}':
          'Muestras: {count} • última vez {lastSeen}',
      '{driver} • {uplift}/100 expected uplift':
          '{driver} • {uplift}/100 mejora esperada',
      '{gain}/100 expected gain • {status}':
          '{gain}/100 ganancia esperada • {status}',
      '{level} priority': 'Prioridad {level}',
      '{minutes} min • {kcal} kcal • {protein} g protein':
          '{minutes} min • {kcal} kcal • {protein} g de proteína',
      '{ms} ms airborne': '{ms} ms en el aire',
      '{n} export|{n} exports|{n} exports':
          '{n} exportación|{n} exportaciones|{n} exportaciones',
      '{n} min|{n} mins|{n} mins': '{n} min|{n} min|{n} min',
      '{n} recent session is currently feeding this academy state.|{n} recent sessions are currently feeding this academy state.|{n} recent sessions are currently feeding this academy state.':
          '{n} sesión reciente alimenta actualmente este estado de la academia.|{n} sesiones recientes alimentan actualmente este estado de la academia.|{n} sesiones recientes alimentan actualmente este estado de la academia.',
      '{n} sekunda lag|{n} sekundy lag|{n} sekund lag':
          '{n} segundo de retraso|{n} segundos de retraso|{n} segundos de retraso',
      '{percent}% confidence': '{percent}% de confianza',
      '{percent}% stabilita': '{percent}% de estabilidad',
      '{percent}% to goal': '{percent}% hacia el objetivo',
      '{phase} (Day {day})': '{phase} (día {day})',
      '{progress} • {count} athletes joined':
          '{progress} • {count} atletas apuntados',
      '{ranks} · {slots} ve slotech': '{ranks} · {slots} en ranuras',
      '{score}/100 momentum': '{score}/100 de impulso',
      '{state} recovery state': 'Estado de recuperación: {state}',
      '{summary} Focus lane: {focus}.': '{summary} Enfoque: {focus}.',
      '{tier} tier · Based on your best personal record ({distance}m in {time})':
          'Nivel {tier} · según tu mejor récord personal ({distance} m en {time})',
      '{type} energy in {event} with readiness {readiness}/100 and {fans} fans watching the climb.':
          'Energía de {type} en {event} con preparación {readiness}/100 y {fans} fans siguiendo tu ascenso.',
      '{unlocked} OF {total} UNLOCKED': '{unlocked} DE {total} DESBLOQUEADOS',
      '{value}% RIZIKO': '{value}% RIESGO',
      '{value}% efektivita': '{value}% de eficiencia',
      '{wins} wins · #{rank} national': '{wins} victorias · #{rank} nacional',
      'Level {from} to level {to}': 'Del nivel {from} al nivel {to}',
      '{body}\n\nThis zone is available in safe mode while the advanced 3D world is being stabilized.':
          '{body}\n\nEsta zona está disponible en modo seguro mientras se estabiliza el mundo 3D avanzado.',
      '{completed} / {total} MEETS DONE':
          '{completed} / {total} COMPETICIONES COMPLETADAS',
      'Lane {lane}': 'Calle {lane}',
      'Prestige {prestige}': 'Prestigio {prestige}',
      '{points} pts': '{points} pts',
      '{score}/100 load health': '{score}/100 estado de carga',
      'Gap: {gap}': 'Brecha: {gap}',
      'Server Time: {time}': 'Hora del servidor: {time}',
      '{date} • {slot} • {sport}': '{date} • {slot} • {sport}',
      'Test complete! Score: {score}':
          '¡Prueba completada! Puntuación: {score}',
      'Week {week}': 'Semana {week}',
      'Clients: {count}': 'Clientes: {count}',
      '{source} • {count} biomarkers': '{source} • biomarcadores: {count}',
      '{count} IN BUFFER': '{count} EN BÚFER',
      '{n} Kudos|{n} Kudos|{n} Kudos': '{n} aplauso|{n} aplausos|{n} aplausos',
      'Log the signal for {date} so the coach can decide how aggressive today should be.':
          'Registra la señal para {date} para que el entrenador pueda decidir cuán exigente debe ser hoy.',
      '{count} quality runs contributed to this estimate in {range}. The model now leans on your best recent valid efforts, so rebuilding fitness after a break should look more like a controlled rise instead of being flattened by easy days.':
          'A esta estimación han contribuido {count} carreras de calidad ({range}). El modelo ahora se apoya en tus mejores esfuerzos válidos recientes, así que recuperar la forma tras un parón debería verse como una subida controlada en vez de quedar aplanada por los días suaves.',
      'Why now: {reason}': 'Por qué ahora: {reason}',
      'Week {week} · {round} · {event}': 'Semana {week} · {round} · {event}',
      'Load: {load}%': 'Carga: {load}%',
      'EXPERT TIP: {tip}': 'CONSEJO DE EXPERTO: {tip}',
      '{count} clients · {retention}': 'Clientes: {count} · {retention}',
      'Verdict updated to {verdict}.': 'Veredicto actualizado a {verdict}.',
      'Time: {time}': 'Hora: {time}',
      '{n} Comment|{n} Comments|{n} Comments':
          '{n} comentario|{n} comentarios|{n} comentarios',
      '+{xp} XP (Nutrition & Resilience)': '+{xp} XP (Nutrición y resiliencia)',
      'Export failed: {error}': 'Error al exportar: {error}',
      'Edit {discipline} Power': 'Editar potencia: {discipline}',
      'Athlete card export failed: {error}':
          'Error al exportar la tarjeta del atleta: {error}',
      '{name} Upgraded': 'Mejorado: {name}',
      'COACH — {phase}': 'ENTRENADOR — {phase}',
      'PRO TIP: {tip}': 'CONSEJO PRO: {tip}',
      '{score}/100 conversion health': '{score}/100 salud de conversión',
      'Error saving configuration: {error}':
          'Error al guardar la configuración: {error}',
      'Time Saved: -{seconds}s': 'Tiempo ahorrado: -{seconds}s',
      '{phase} phase • {date}': 'Fase {phase} • {date}',
      'Readiness: {title}': 'Preparación: {title}',
      'Now Level {level}': 'Ahora nivel {level}',
      '{delta} fans': '{delta} fans',
      'Recommended: {type}': 'Recomendado: {type}',
      'Predominant in: {duration}': 'Predominante en: {duration}',
      'Monthly price: {price}': 'Precio mensual: {price}',
      'Exchange {number}': 'Relevo {number}',
      '{n} ad left today.|{n} ads left today.|{n} ads left today.':
          'Hoy queda {n} anuncio.|Hoy quedan {n} anuncios.|Hoy quedan {n} anuncios.',
      'Wind {wind}': 'Viento {wind}',
      'Week {week} / 20': 'Semana {week} / 20',
      'Energy: {energy}%': 'Energía: {energy}%',
      '{n} call|{n} calls|{n} calls': '{n} llamada|{n} llamadas|{n} llamadas',
      'State: {state}': 'Estado: {state}',
      'Lvl {level}': 'Nv. {level}',
      '{n} pt|{n} pts|{n} pts': '{n} pto|{n} ptos|{n} ptos',
      '{seconds}s ACTIVE': '{seconds}s ACTIVO',
      'Remaining today: {n} ad. First reward = 50 XP, then 10 XP for the next five.|Remaining today: {n} ads. First reward = 50 XP, then 10 XP for the next five.|Remaining today: {n} ads. First reward = 50 XP, then 10 XP for the next five.':
          'Restantes hoy: {n} anuncio. Primera recompensa = 50 XP, luego 10 XP para los cinco siguientes.|Restantes hoy: {n} anuncios. Primera recompensa = 50 XP, luego 10 XP para los cinco siguientes.|Restantes hoy: {n} anuncios. Primera recompensa = 50 XP, luego 10 XP para los cinco siguientes.',
      '{value} Ratio': 'Ratio {value}',
      'Unlocked {date}': 'Desbloqueado {date}',
      'National Rank: #{rank}': 'Puesto nacional: #{rank}',
      'Next unlock: {title}': 'Próximo desbloqueo: {title}',
      'Conversion score: {score}': 'Puntuación de conversión: {score}',
      'Deep Link ID: {id}': 'ID de enlace profundo: {id}',
      'TACTICAL BATTLEFIELD MAP: {district}':
          'MAPA TÁCTICO DEL CAMPO DE BATALLA: {district}',
      'Prestige {value}': 'Prestigio {value}',
      '{event} · Week {week}': '{event} · semana {week}',
      'SEASON {season}': 'TEMPORADA {season}',
      '{n} tracked|{n} tracked|{n} tracked':
          '{n} seguido|{n} seguidos|{n} seguidos',
      '{window} · {count} participants': '{window} · participantes: {count}',
      'Flow {level}/4': 'Flujo {level}/4',
      'Failed to set degradation simulation: {error}':
          'No se pudo configurar la simulación de degradación: {error}',
      'RANK: #{rank}': 'PUESTO: #{rank}',
      '{n} module|{n} modules|{n} modules':
          '{n} módulo|{n} módulos|{n} módulos',
      'Bonus: {bonus}': 'Bonificación: {bonus}',
      'START SEASON {season}': 'INICIAR TEMPORADA {season}',
      'Use "{query}"': 'Usar "{query}"',
      'Target: {value}': 'Objetivo: {value}',
      'Cycle log updated: {symptom}':
          'Registro del ciclo actualizado: {symptom}',
      'REPLAY RESULT: {code}': 'RESULTADO DE LA REPETICIÓN: {code}',
      'Wind: {value} m/s': 'Viento: {value} m/s',
      'Day card export failed: {error}':
          'Error al exportar la tarjeta del día: {error}',
      'Last auto-replan trigger: {time}':
          'Última activación del replan automático: {time}',
      'SEASON {season} CALENDAR': 'CALENDARIO DE LA TEMPORADA {season}',
      'Injury: {status} — performance penalty applies':
          'Lesión: {status} — se aplica una penalización al rendimiento',
      '{sensor} · connected {time}': '{sensor} · conectado {time}',
      'Participants: {count}': 'Participantes: {count}',
      'Replay failed: {error}': 'Error al reproducir: {error}',
      'fresh venue': 'sede reciente',
      'latest mark': 'última marca',
      'hot country': 'país destacado',
      'dominant region': 'región dominante',
      'top source': 'fuente principal',
      'This is the freshest winning mark in the current filtered world.':
          'Esta es la marca ganadora más reciente en el mundo filtrado actual.',
      'Fresh venue signal from {venue} keeps this list feeling alive instead of static.':
          'La señal reciente de la sede {venue} mantiene viva esta lista en lugar de estática.',
      'Live Today': 'En vivo hoy',
      'Tomorrow': 'Mañana',
      'Completed': 'Completado',
      'T-{days} days': 'En {days} días',
      'Send meet alerts': 'Enviar alertas del mitin',
      'Notify 1 hour before first discipline starts.':
          'Notificar 1 hora antes de que comience la primera prueba.',
      'Removed meet from event hub':
          'Competición eliminada del centro de eventos',
      'Added meet to event hub': 'Competición añadida al centro de eventos',
      'Removed from athlete watchlist':
          'Eliminado de la lista de atletas seguidos',
      'Added to athlete watchlist': 'Añadido a la lista de atletas seguidos',
      'Reminder alert set for this meet':
          'Alerta de recordatorio configurada para esta competición',
      'Removed reminder alert for this meet':
          'Alerta de recordatorio eliminada para esta competición',
      'Lesson mastered': 'Lección dominada',
      'Mark mastered': 'Marcar como dominada',
      'Mastered': 'Dominada',
      'Drill now': 'Entrenar ahora',
      'Mastery check': 'Comprobación de dominio',
      'Focus {event}': 'Enfoque: {event}',
      '{completed}/{total} mastered': '{completed}/{total} dominadas',
      'Journey markers': 'Hitos de la temporada',
      'Season checkpoints in view':
          'Puntos de control de la temporada a la vista',
      'Story mode': 'Modo historia',
      'Progress reads like one arc':
          'El progreso se lee como un arco coherente',
      '{n} marker|{n} markers|{n} markers':
          '{n} marcador|{n} marcadores|{n} marcadores',
      'Primary': 'Métrica principal',
      'Secondary': 'Métrica secundaria',
      'Countdown': 'Cuenta regresiva',
      'Race pressure window': 'Ventana de presión de carrera',
      'Mental cue': 'Clave mental',
      'Keep the execution simple': 'Mantén la ejecución simple',
      'Conditions': 'Condiciones',
      'Pacing': 'Ritmo de carrera',
      'Surface system signals': 'Señales del sistema de superficies',
      'This is what makes the layer better than normal widgets: it is built around decision priority, not around mirroring app chrome.':
          'Esto hace que la capa sea superior a los widgets normales: prioriza decisiones en lugar de replicar la interfaz.',
      'Native surface export': 'Exportación nativa de superficies',
      'This layer turns surface presets into widget-ready payloads for iOS storage, so the system is prepared for native widgets and watch surfaces instead of stopping at mock previews.':
          'Esta capa convierte ajustes de superficies en cargas útiles listas para almacenamiento iOS, listas para widgets nativos y reloj.',
      'Waiting for first export': 'Esperando primera exportación',
      'App Group ready': 'App Group listo',
      'Local defaults fallback': 'Respaldo de almacenamiento local',
      'Export the current surface logic to native storage and make the widget layer operationally ready.':
          'Exporta la lógica de superficies al almacenamiento nativo y activa la capa de widgets.',
      'Storage': 'Almacenamiento',
      'Exported': 'Exportado',
      '{exported}/{total} surfaces': '{exported}/{total} superficies',
      'Last sync': 'Última sincronización',
      'Not exported yet': 'Aún no exportado',
      'Native Live Activity on Lockscreen (iOS Lockscreen)':
          'Live Activity nativa en pantalla de bloqueo (iOS Lockscreen)',
      'Lockscreen Live Activity simulator. Choose a template, configure parameters, and sync it with your system via the export payload bridge.':
          'Simulador de actividades en vivo en pantalla de bloqueo. Elige una plantilla, ajusta parámetros y sincronízala con el sistema.',
      'Jet Lag window': 'Ventana de Jet Lag',
      'Surface presets': 'Plantillas de superficies',
      'Each preset is a previewable surface logic, not just a style tile. Su valor radica en priorizar la señal clave en espacio reducido.':
          'Cada plantilla es lógica visualizable, no una baldosa de estilo. Su valor radica en priorizar la señal clave en espacio reducido.',
      'Creator mode exports': 'Exportaciones de modo creador',
      'This is now a real creator workflow: render-ready athlete cards with direct share/export actions for IG and TikTok-native surfaces.':
          'Flujo de creador real: tarjetas de atletas listas para renderizar con exportación directa para Instagram y TikTok.',
      'Headline': 'Titular',
      'Preparing export...': 'Preparando exportación...',
      'Share creator surface': 'Compartir tarjeta de creador',
      'Instagram Story': 'Historia de Instagram',
      'HALO BLUR (GLOW)': 'DESENFOQUE DE HALO (GLOW)',
      'GLASS OPACITY': 'OPACIDAD DEL CRISTAL',
      'METRIC FONT SIZE': 'TAMAÑO DE FUENTE DE MÉTRICA',
      'THEME ACCENT COLOR': 'COLOR TEMÁTICO',
      'Preset name': 'Nombre de plantilla',
      'Surface type': 'Tipo de superficie',
      'Secondary label': 'Etiqueta secundaria',
      'Priority label': 'Etiqueta de prioridad',
      'Native payload exported for {count} surfaces.':
          'Carga nativa exportada para {count} superficies.',
      'Native payload export completed.':
          'Exportación de datos nativos completada.',
      'Tomorrow protection': 'Protección para mañana',
      'Open nutrition': 'Abrir nutrición',
      'Open recovery': 'Abrir recuperación',
      'The app analyzed your real training activity over the last 30 days and derived the following key parameters for your training zones.':
          'La aplicación analizó tu actividad de entrenamiento real de los últimos 30 días y dedujo los siguientes parámetros clave para tus zonas.',
      'Do you want to apply these parameters and completely reconfigure your heart rate, pace and power zones based on real data?':
          '¿Deseas aplicar estos parámetros y reconfigurar por completo tus zonas de pulso, ritmo y potencia según datos reales?',
      'Max Heart Rate (HRmax)': 'Frecuencia cardíaca máxima (FCmáx)',
      'Resting Heart Rate (HRrest)': 'Frecuencia cardíaca en reposo (FCreposo)',
      'Lactate Threshold HR (LTHR)': 'Umbral de lactato (LTHR)',
      '12-Minute Distance': 'Distancia en 12 minutos',
      'Functional Threshold Power (FTP)': 'Potencia umbral funcional (FTP)',
      'Estimated Max HR': 'FC máx. estimada',
      'Estimated Resting HR': 'FC reposo estimada',
      'Estimated LTHR': 'LTHR estimado',
      'Running Calculator & Zones': 'Calculadora de carrera y zonas',
      'Determine your VDOT index from a reference run and get instant training zones and estimated race times. The calculator automatically adjusts (slows) paces depending on heat and altitude.':
          'Determina tu índice VDOT a partir de una carrera de referencia y obtén zonas de entrenamiento instantáneas y tiempos estimados. La calculadora ajusta automáticamente los ritmos según el calor y la altitud.',
      'PACE ADJUSTMENT SHIFT': 'CAMBIO DE CORRECCIÓN DE RITMO',
      'OPTIMAL CLIMATE': 'CLIMA ÓPTIMO',
      'CAUSED SLOWDOWN: +{pct}%': 'DESACELERACIÓN: +{pct}%',
      '5K BENCHMARK TIME': 'TIEMPO DE REFERENCIA EN 5K',
      'Revert to my actual effort': 'Volver a mi rendimiento real',
      'AMBIENT AIR TEMPERATURE (°C)': 'TEMPERATURA AMBIENTE (°C)',
      'TRAINING ALTITUDE (M)': 'ALTITUD DE ENTRENAMIENTO (M)',
      'YOUR DANIELS VDOT INDEX': 'TU ÍNDICE VDOT DE DANIELS',
      'High correlation with VO2 Max': 'Alta correlación con VO2 Máx',
      'TRAINING PACES & PACE ZONES': 'RITMOS DE ENTRENAMIENTO Y ZONAS DE RITMO',
      'RACE TIME PREDICTIONS': 'PREDICCIONES DE TIEMPO DE CARRERA',
      'WEATHER & CLIMATE RECOMMENDATION':
          'RECOMENDACIÓN METEOROLÓGICA Y CLIMÁTICA',
      'RACE TACTICS & GHOST RUNNER': 'TÁCTICA DE CARRERA Y GHOST RUNNER',
      'PACING STRATEGY': 'ESTRATEGIA DE RITMO',
      'TACTICS & FUELING PLAN': 'TÁCTICA Y PLAN DE NUTRICIÓN',
      'KM SPLITS BREAKDOWN': 'DESGLOSE DE RITMO POR KILÓMETRO',
      'START GHOST RUNNER': 'INICIAR GHOST RUNNER',
      'Close tactics': 'Cerrar táctica',
      'TARGET TIME': 'TIEMPO OBJETIVO',
      'POWER (EST)': 'POTENCIA (EST)',
      'AUTONOMOUS AI TRAINING ASSISTANT':
          'ASISTENTE DE ENTRENAMIENTO DE IA AUTÓNOMO',
      'OPTIMAL STRAIN': 'CARGA ÓPTIMA',
      'ACTIVE RECOVERY': 'RECUPERACIÓN ACTIVA',
      'REDUCED STRAIN': 'CARGA REDUCIDA',
      'INPUT METABOLIC SIGNALS': 'SEÑALES METABÓLICAS DE ENTRADA',
      'Muscle / Physical Strain (Garmin HRV)':
          'Carga muscular / física (Garmin HRV)',
      'Subjective Mental Strain (Stress)': 'Carga mental subjetiva (Estrés)',
      'CNS Cognitive Fatigue (Stroop Test)':
          'Fatiga cognitiva del SNC (Prueba de Stroop)',
      'APPROVE & ADAPT PLAN': 'APROBAR Y ADAPTAR PLAN',
      'AI Autopilot successfully adapted the weekly plan. Strain Budget set to {budget}.':
          '🤖 El autopiloto de IA adaptó con éxito el plan semanal. Presupuesto de carga fijado en {budget}.',
      'NEXT-DAY READINESS (PREDICTOR)': 'PREPARACIÓN PARA MAÑANA (PREDICTOR)',
      'Ready for load': 'Listo para la carga',
      'Slightly fatigued': 'Ligeramente fatigado',
      'Caution needed': 'Precaución necesaria',
      'Rest required': 'Descanso necesario',
      'Show calculation factors ({count})':
          'Mostrar factores de cálculo ({count})',
      'LOAD RATIO (ACWR)': 'PROPORCIÓN DE CARGA (ACWR)',
      'NOT ENOUGH DATA YET': 'AÚN NO HAY SUFICIENTES DATOS',
      'MICROCYCLE STORY': 'HISTORIA DEL MICROCICLO',
      'WEEKLY AI REPORT': 'INFORME SEMANAL DE IA',
      'MONTHLY SUMMARY': 'RESUMEN MENSUAL',
      'START CHAT WITH AI COACH': 'INICIAR CHAT CON COACH DE IA',
      'Not enough data yet': 'Aún no hay suficientes datos',
      'Under-training': 'Subentrenamiento',
      'Optimal Sweet Spot': 'Sweet spot óptimo',
      'High Injury Risk': 'Alto riesgo de lesión',
      'Over-training Danger Zone': 'Zona de peligro por sobreentrenamiento',
      'Easy Recovery': 'Recuperación fácil',
      'Tempo Session': 'Sesión de ritmo',
      'Extreme Threshold': 'Umbral extremo',
      'Active days': 'Días activos',
      'Nutrition days': 'Días de nutrición',
      'Longest streak': 'Racha más larga',
      'Refresh streaks': 'Actualizar rachas',
      'Select activities': 'Seleccionar actividades',
      'Import {n} activities': 'Importar {n} actividades',
      'Voice Input': 'Entrada de voz',
      'Processing...': 'Procesando...',
      'New chat': 'Nuevo chat',
      'Ask your AI Coach': 'Pregunta a tu coach de IA',
      'Ask anything about training zones, VO2max, nutrition, or recovery debt.':
          'Pregunta cualquier duda sobre zonas de entrenamiento, VO2máx, nutrición o deuda de recuperación.',
      'Write a message...': 'Escribe un mensaje...',
      'AI Coach Chat': 'Chat con Coach de IA',
      'Coach Persona': 'Personalidad del coach',
      'Listening...': 'Escuchando...',
      'Playing Coach Voice...': 'Reproduciendo voz del coach...',
      'Data Nerd': 'Analista de datos',
      'Tough Love Sergeant': 'Sargento exigente',
      'Zen Master': 'Maestro Zen',
      'Cheerleader': 'Motivador',
      'Total Distance': 'Distancia total',
      'Total Time': 'Tiempo total',
      'Sessions': 'Sesiones',
      'Record live activity': 'Registrar actividad en vivo',
      'Track GPS, distance, pace or speed directly from your phone.':
          'Registra GPS, distancia, ritmo o velocidad directamente desde tu teléfono.',
      'Add manually': 'Añadir manualmente',
      'Log a completed workout with custom values.':
          'Registra un entrenamiento completado con valores personalizados.',
      'Import file': 'Importar archivo',
      'Bring in GPX, FIT or TCX activity files.':
          'Importa archivos de actividad GPX, FIT o TCX.',
      'See what the latest session means before you stack the next load.':
          'Comprende el impacto de la última sesión antes de sumar más carga.',
      'Open streaks': 'Abrir rachas',
      'Check whether discipline, protein or recovery is the live repeatable edge.':
          'Comprueba si la disciplina, la proteína o la recuperación son tu ventaja clave.',
      'Track live': 'Seguir en vivo',
      'Add session': 'Añadir sesión',
      'Strava connected': 'Strava conectada',
      'Connect flow ready': 'Listo para conectar',
      'Weekly guardrails': 'Límites semanales',
      'Latest readout': 'Última lectura',
      'Meaningful loop': 'Bucle significativo',
      'Athletic reports': 'Informes atléticos',
      'Hide Map': 'Ocultar mapa',
      'Show Map': 'Mostrar mapa',
      'Share performance card': 'Compartir tarjeta de rendimiento',
      'Open overlay studio': 'Abrir estudio de capas',
      'Sharing...': 'Compartiendo...',
      'Generate a clean shareable story card from this activity in seconds.':
          'Genera una tarjeta de historia compartible y limpia de esta actividad en segundos.',
      'Ideal for a PB run, race result, long run, or clean comeback post.':
          'Ideal para mejor marca personal, resultado de carrera, tirada larga o publicación de regreso.',
      'None': 'Ninguno',
      'Saving...': 'Guardando...',
      'Selected': 'Seleccionado',
      'Runs': 'Carreras',
      'ATHLETE WEALTH & STORE': 'BÓVEDA DE ATLETA Y TIENDA',
      'Refresh balance': 'Actualizar saldo',
      'Purchase complete! 💎': '¡Compra completada! 💎',
      'You successfully purchased {title} (+{gems} 💎 and +{bonusCredits} EC). Your account has been updated.':
          'Has comprado con éxito {title} (+{gems} 💎 y +{bonusCredits} EC). Tu cuenta ha sido actualizada.',
      'Purchase was cancelled or failed.': 'La compra fue cancelada o falló.',
      'Reward credited: +{gems} 💎 and +{credits} EC!':
          '¡Recompensa acreditada: +{gems} 💎 y +{credits} EC!',
      'Failed to load video. Please try again later.':
          'No se pudo cargar el video. Por favor, inténtalo de nuevo más tarde.',
      'Not enough gems! You need at least {gems} 💎.':
          '¡Diamantes insuficientes! Necesitas al menos {gems} 💎.',
      'Exchanged {gems} 💎 for {credits} EC!':
          '¡{gems} 💎 canjeados por {credits} EC!',
      'Starter Pack already claimed.':
          'El paquete de inicio ya ha sido adquirido.',
      'Starter Pack activated! ⚡️': '¡Paquete de inicio activado! ⚡️',
      'You received 150 💎, 35,000 EC, and 1x Streak Shield. Your streak is safe!':
          '¡Recibiste 150 💎, 35.000 EC y 1x Escudo de racha! ¡Tu racha está protegida!',
      'Starter Pack purchase was cancelled.':
          'Se canceló la compra del paquete de inicio.',
      'Not enough gems! You need {cost} 💎 for a Streak Shield.':
          '¡Diamantes insuficientes! Necesitas {cost} 💎 para un Escudo de racha.',
      'Streak Shield purchased! You have {count}x 🛡️':
          '¡Escudo de racha comprado! Tienes {count}x 🛡️',
      'GREAT': 'GENIAL',
      'ELITE VIP ACTIVE': 'ELITE VIP ACTIVO',
      'VIP MEMBERSHIP ACTIVE': 'MEMBRESÍA VIP ACTIVA',
      'STANDARD ACCOUNT': 'CUENTA ESTÁNDAR',
      'ELITE VIP 👑': 'ELITE VIP 👑',
      'OLYMPIC PRO': 'OLYMPIC PRO',
      'FREE ATHLETE': 'ATLETA GRATUITO',
      '25% Boutique Discount & VIP Status':
          '25% Descuento Boutique y Estado VIP',
      '15% Boutique Discount & 3D Races':
          '15% Descuento Boutique y Carreras 3D',
      'Unlock premium boutique discounts and 3D races':
          'Desbloquea descuentos exclusivos en boutique y carreras 3D',
      'Monthly sponsor dividend: +50,000 EC / +500 💎':
          'Dividendo mensual de patrocinio: +50.000 EC / +500 💎',
      'Weekly sponsor dividend: +25,000 EC / +50 💎':
          'Dividendo semanal de patrocinio: +25.000 EC / +50 💎',
      'Upgrade to Runcyra PRO or ELITE and get regular gems and coins.':
          'Mejora a Runcyra PRO o ELITE y recibe gemas y créditos regularmente.',
      'GET VIP MEMBERSHIP': 'OBTENER MEMBRESÍA VIP',
      'ENERGY CREDITS': 'CRÉDITOS DE ENERGÍA',
      'DIAMOND GEMS': 'GEMAS DE DIAMANTE',
      'Daily Free Reward': 'Recompensa diaria gratis',
      'Watch a video and get +5 💎 and +2,500 EC ({count} left today)':
          'Mira un video y obtén +5 💎 y +2.500 EC ({count} restantes hoy)',
      'WATCH': 'VER',
      'EXHAUSTED': 'AGOTADO',
      'Olympic Starter Pack activated ✓ (Thank you for your support!)':
          '¡Paquete de inicio olímpico activado! ✓ (¡Gracias por tu apoyo!)',
      'LIMITED OFFER': 'OFERTA LIMITADA',
      '-80% DISCOUNT': '-80% DE DESCUENTO',
      'Olympic Starter Pack ⚡️': 'Paquete de inicio olímpico ⚡️',
      'Exclusive bundle for a rocket start and streak protection.':
          'Paquete exclusivo para un inicio explosivo y protección de racha.',
      'Diamonds': 'Diamantes',
      'Energy EC': 'Energía EC',
      'Streak Shield': 'Escudo de racha',
      'Originally {price}': 'Antes {price}',
      'GET FOR {price}': 'OBTENER POR {price}',
      'STREAK SHIELD 🛡️': 'ESCUDO DE RACHA (STREAK SHIELD) 🛡️',
      'Running streak protection': 'Protección de racha continua',
      '{count}x IN STOCK': '{count}x EN STOCK',
      'Missed a day due to illness or fatigue? The shield activates automatically and your streak stays intact.':
          '¿Te saltaste un día por enfermedad o fatiga? El escudo se activa automáticamente y tu racha se mantiene intacta.',
      'Price: ': 'Precio: ',
      'BUY FOR {gems} 💎': 'COMPRAR POR {gems} 💎',
      'DIAMOND GEM VAULT 💎': 'BÓVEDA DE DIAMANTES: PAQUETES 💎',
      'Official in-app purchases for immediate gear and recovery upgrades.':
          'Compras oficiales integradas para mejorar inmediatamente tu equipo y recuperación.',
      'Pouch of Diamonds': 'Bolsa de diamantes',
      'Sack of Diamonds': 'Saco de diamantes',
      'Chest of Diamonds': 'Cofre de diamantes',
      'Olympic Safe': 'Cofre fuerte olímpico',
      'MOST POPULAR': 'MÁS POPULAR',
      'BEST VALUE': 'MEJOR VALOR',
      'VIP MAX': 'VIP MÁX',
      '+{gems} 💎  |  +{credits} EC bonus':
          '+{gems} 💎  |  +{credits} EC de bonificación',
      'EXCHANGE: GEMS TO ENERGY': 'CASA DE CAMBIO: GEMAS A ENERGÍA',
      'Exchange 10 💎 for 15,000 EC': 'Canjear 10 💎 por 15.000 EC',
      'Instant conversion with no fees':
          'Conversión instantánea sin comisiones',
      'EXCHANGE': 'CANJEAR',
      'ARSENAL': 'ARSENAL',
      'Equipped gear': 'Equipamiento equipado',
      'Missing {coins} for bundle {name}':
          'Te faltan {coins} para el conjunto {name}',
      'Purchased and equipped: {item}': 'Comprado y equipado: {item}',
      'Daily deal — {discount}% off.':
          'Oferta del día: {discount}% de descuento.',
      'Item will be equipped immediately after purchase.':
          'El objeto se equipará inmediatamente tras la compra.',
      'Balance after purchase': 'Saldo tras la compra',
      'Bundle {name}': 'Conjunto {name}',
      'Collection activates and adds its set bonus.':
          'La colección se activa y añade su bonificación de conjunto.',
      'OWNED': 'EN PROPIEDAD',
      'PRESTIGE {prestige}': 'PRESTIGIO {prestige}',
      'SPONSORED': 'PATROCINADO',
      'UNLOCK IN PRO': 'DESBLOQUEAR EN PRO',
      'UNLOCK IN PLUS': 'DESBLOQUEAR EN PLUS',
      'Data not available.': 'Datos no disponibles.',
      'Send support email to {email}': 'Enviar correo de soporte a {email}',
      'Fan': 'Aficionado',
      'Live Beacon is unavailable in offline mode.':
          'Live Beacon no está disponible sin conexión.',
      'Track my live workout ({athlete}) on RunCyra Live Beacon: {url}':
          'Sigue mi entrenamiento en vivo ({athlete}) en RunCyra Live Beacon: {url}',
      'Server connection is offline. Stay disciplined and focus on safe completion of your planned session once connected again.':
          'La conexión al servidor está sin conexión. Mantén la disciplina y completa tu sesión cuando recuperes conexión.',
      'Give me a tough challenge!': '¡Dame un reto difícil!',
      'How do I push through fatigue?': '¿Cómo supero la fatiga?',
      'Why run block starts?': '¿Por qué entrenar salidas de tacos?',
      'Server connection is offline. Take a deep breath, prioritize recovery, and check your connection before asking again.':
          'El servidor está sin conexión. Respira hondo, prioriza tu recuperación y revisa tu conexión antes de volver a preguntar.',
      'How should I breathe today?': '¿Cómo debo respirar hoy?',
      'How to calm my mind before a race?':
          '¿Cómo calmar la mente antes de una carrera?',
      'What to do for calf tightness?':
          '¿Qué hacer ante sobrecarga en el gemelo?',
      'Offline right now, but keep showing up! Check your connection and try sending your message again soon.':
          'Sin conexión ahora mismo, ¡pero sigue adelante! Revisa tu conexión e inténtalo de nuevo pronto.',
      'I need encouragement!': '¡Necesito ánimos!',
      'How to celebrate today\'s workout?':
          '¿Cómo celebrar el entrenamiento de hoy?',
      'Hydration recommendations': 'Recomendaciones de hidratación',
      'Sorry, the server is currently unavailable. Please check your internet connection and try sending your question again.':
          'Lo sentimos, el servidor no está disponible en este momento. Comprueba tu conexión a internet e intenta enviar tu consulta de nuevo.',
      'What is my ACWR ratio?': '¿Cuál es mi ratio ACWR?',
      'Explain Zone 2 training': 'Explica el entrenamiento en Zona 2',
      'Offline Mode (On-device)': 'Modo sin conexión (En el dispositivo)',
      'Online Mode (Cloud Sync)': 'Modo en línea (Sincronización en la nube)',
      'The app works 100% offline. Disciplines, local biometrics, and workouts are saved directly on your device.':
          'La aplicación funciona 100 % sin conexión. Las disciplinas, la biometría local y los entrenamientos se guardan directamente en tu dispositivo.',
      'The app syncs your workouts and backups with cloud services.':
          'La aplicación sincroniza tus entrenamientos y copias de seguridad con los servicios en la nube.',
      'Anti-Cheat: Unrealistic maximum running speed ({speed} km/h). Workout was rejected.':
          'Antitrampas: Se detectó una velocidad máxima poco realista ({speed} km/h). Entrenamiento rechazado.',
      'Anti-Cheat: Average speed ({speed} km/h) exceeds human biological limits for continuous running.':
          'Antitrampas: La velocidad media ({speed} km/h) supera los límites biológicos humanos para correr de forma continua.',
      'Anti-Cheat: Mismatch detected between high pace ({speed} km/h) and low heart rate ({hr} bpm). Possible assisted movement.':
          'Antitrampas: Desajuste detectado entre ritmo alto ({speed} km/h) y frecuencia cardíaca baja ({hr} bpm). Posible asistencia mecánica.',
      'Offline mode: Workout was signed locally and queued for sync.':
          'Modo sin conexión: El entrenamiento se firmó localmente y se puso en cola para sincronizar.',
      'Workout verified by anti-cheat and saved.':
          'Entrenamiento verificado por el sistema antitrampas y guardado.',
      'AWS ingestion server is temporarily unavailable. Workout was saved safely locally.':
          'El servidor de ingesta de AWS no está disponible temporalmente. El entrenamiento se guardó localmente de forma segura.',
      'Invalid response format from server':
          'Formato de respuesta del servidor no válido',
      'Could not retrieve a response.': 'No se pudo obtener una respuesta.',
      'Running Training & Zone 2 (Offline Cache)':
          'Entrenamiento de carrera y Zona 2 (Caché sin conexión)',
      'What are my weak spots?': '¿Cuáles son mis puntos débiles?',
      'Signed in with Google. Data restored from cloud.':
          'Sesión iniciada con Google. Datos restaurados desde la nube.',
      'Google account connected successfully.':
          'Cuenta de Google conectada correctamente.',
      'Signed in with Apple. Data restored from cloud.':
          'Sesión iniciada con Apple. Datos restaurados desde la nube.',
      'Apple account connected successfully.':
          'Cuenta de Apple conectada correctamente.',
      'Apple sign-in failed: {error}':
          'Error al iniciar sesión con Apple: {error}',
      'Sign out of account?': '¿Cerrar sesión?',
      'Your data remains safely stored in the cloud and on your device. Cloud sync will pause until you sign in again.':
          'Tus datos permanecen seguros en la nube y en tu dispositivo. La sincronización se pausará hasta el próximo inicio de sesión.',
      'You have been signed out.': 'Has cerrado sesión correctamente.',
      'Cloud sync completed successfully.':
          'Sincronización en la nube completada.',
      'Backup skipped: {reason}': 'Copia omitida: {reason}',
      'no changes': 'sin cambios',
      'Restore data from cloud?': '¿Restaurar datos desde la nube?',
      'Downloads your saved workouts, personal records, and settings from cloud backup.':
          'Descarga tus entrenamientos guardados, récords personales y ajustes desde la nube.',
      'Download and restore data': 'Descargar y restaurar datos',
      'Data successfully restored from cloud.':
          'Datos restaurados correctamente desde la nube.',
      'Backup restore failed: {error}': 'Error al restaurar la copia: {error}',
      'Backup restore failed.': 'Error al restaurar la copia.',
      'Cloud backup found, local data is up to date.':
          'Copia encontrada en la nube; tus datos locales están al día.',
      'No cloud backup found.': 'No se encontró ninguna copia en la nube.',
      'Permanently delete account?': '¿Eliminar la cuenta permanentemente?',
      'This action is irreversible under Apple Guideline 5.1.1 and GDPR. All cloud data, workouts, personal records, and local storage will be permanently deleted.':
          'Esta acción es irreversible según las normas de Apple 5.1.1 y el RGPD. Se eliminarán permanentemente todos tus datos en la nube, entrenamientos, récords y almacenamiento local.',
      'DELETE PERMANENTLY': 'ELIMINAR PERMANENTEMENTE',
      'Failed to delete cloud data. Local data was preserved — check your connection and try again.':
          'No se pudieron eliminar los datos en la nube. Los datos locales se conservaron; revisa tu conexión e inténtalo de nuevo.',
      'Your account and all associated data were permanently deleted.':
          'Tu cuenta y todos los datos asociados se eliminaron permanentemente.',
      'Account deletion error: {error}': 'Error al eliminar la cuenta: {error}',
      'Not available': 'No disponible',
      'Cloud backup diagnostics': 'Diagnóstico de copia en la nube',
      'Local storage': 'Almacenamiento local',
      'Loading...': 'Cargando...',
      '{keys} keys ({total} entries)': '{keys} claves ({total} registros)',
      'Last cloud backup': 'Última copia en la nube',
      'Verifying...': 'Verificando...',
      'Not signed in': 'No conectado',
      'Backup not found': 'Copia no encontrada',
      'Last data restore': 'Última restauración',
      'Pending outgoing changes': 'Cambios pendientes por enviar',
      'Changes pending': 'Cambios pendientes',
      'Up to date': 'Al día',
      'Last sync error': 'Último error de sincronización',
      'No errors': 'Ninguno',
      'PROFILE & CLOUD ACCOUNT': 'PERFIL Y CUENTA EN LA NUBE',
      'Workout data, personal records, and biometrics are encrypted in the cloud.':
          'Tus entrenamientos, récords y biometría están cifrados de forma segura en la nube.',
      'Google account': 'Cuenta de Google',
      'Backup error': 'Error de copia',
      'Sync pending': 'Sync pendiente',
      'Backup active': 'Copia activa',
      'Sync now': 'Sincronizar ahora',
      'Upload latest workouts to cloud':
          'Subir los últimos entrenamientos a la nube',
      'Restore from backup': 'Restaurar desde copia',
      'Download workouts and PRs from cloud':
          'Descargar entrenamientos y récords desde la nube',
      'Cloud backup details': 'Detalles de la copia en la nube',
      'View': 'Ver',
      'Delete account and personal data': 'Eliminar cuenta y datos personales',
      'Irreversible deletion of account and all data under Apple & GDPR rules':
          'Eliminación irreversible de la cuenta y todos los datos según Apple y RGPD',
      'CLOUD BACKUP & SYNC': 'COPIA Y SINCRONIZACIÓN EN LA NUBE',
      'Sign in for automatic encrypted backup of workouts, biometrics, and cross-device sync.':
          'Inicia sesión para obtener copias cifradas automáticas de entrenamientos, biometría y sincronización entre dispositivos.',
      'Back up your athlete profile': 'Respalda tu perfil de atleta',
      'Sign in with Google or Apple to keep your training data, personal records, and biomechanics safe.':
          'Inicia sesión con Google o Apple para mantener seguros tus entrenamientos, récords personales y análisis biomecánicos.',
      'By signing in, you agree to ': 'Al iniciar sesión aceptas ',
      'Continue with Apple': 'Continuar con Apple',
      'Continue with Google': 'Continuar con Google',
      'Full effort': 'Esfuerzo máximo',
      'Maintenance': 'Mantenimiento',
      'Today\'s load & intensity': 'Carga e intensidad de hoy',
      'Today\'s target workout distance':
          'Distancia objetivo del entrenamiento de hoy',
      'Could not complete Strava connection. Please check your internet connection and try authorizing again.':
          'No se pudo completar la conexión con Strava. Comprueba tu conexión a internet e inténtalo de nuevo.',
      'Help Center & Support': 'Centro de ayuda y soporte',
      'No synced weekly telemetry available yet. Connect to sync your recent runs.':
          'Aún no hay telemetría semanal sincronizada. Conéctate para sincronizar tus carreras recientes.',
      'Failed to publish Live Beacon to server. Link was not shared.':
          'No se pudo publicar Live Beacon en el servidor. No se compartió el enlace.',
      'Add running shoes in your profile to plan shoe-matched routes.':
          'Añade zapatillas en tu perfil para planificar rutas adaptadas a tu calzado.',
      'Illustrative preview loop — open Road Route Planner for turn-by-turn navigation & GPX export.':
          'Bucle ilustrativo de vista previa: abre el planificador real para navegación y exportación GPX.',
      'Open Road Route Planner': 'Abrir planificador por carretera',
      'Copy summary': 'Copiar resumen',
      'Offline': 'Sin conexión',
      'Online': 'En línea',
      'REMOVE ADS WITH PLUS': 'ELIMINAR ANUNCIOS CON PLUS ⚡',
      'Failed to calculate route. Please try again.':
          'No se pudo calcular la ruta. Inténtalo de nuevo.',
      'Could not load territory overview.':
          'No se pudo cargar el resumen de territorios.',
      'Could not save auto-pause preference.':
          'No se pudo guardar la preferencia de pausa automática.',
      'Could not load live segments.':
          'No se pudieron cargar los segmentos en vivo.',
      'Session saved locally, but route sync failed.':
          'Sesión guardada localmente, pero falló la sincronización de ruta.',
      'PLUS MEMBERSHIP ACTIVE': 'MEMBRESÍA PLUS ACTIVA',
      'RUNCYRA PLUS': 'RUNCYRA PLUS',
      'Ad-free experience & 2x XP boost active':
          'Experiencia sin anuncios y doble XP activos',
      'Upgrade to PRO or ELITE for boutique discounts and recurring rewards.':
          'Actualiza a PRO o ELITE para descuentos en la boutique y recompensas periódicas.',
      'Limited offer -80%': 'Oferta limitada -80%',
      'Unlock in Store': 'Desbloquear en tienda',
      'Help Center': 'Centro de ayuda',
      'Support and bug report': 'Soporte e informe de errores',
      'Need help or hit an issue? We attach a non-personal diagnostics summary (reports: {count}, backup status: {error}).':
          '¿Necesitas ayuda o encontraste un problema? Adjuntamos un resumen de diagnóstico sin datos personales (informes: {count}, estado de copia: {error}).',
      'Need help or hit an issue? We attach a non-personal diagnostics summary (reports: {count}).':
          '¿Necesitas ayuda o encontraste un problema? Adjuntamos un resumen de diagnóstico sin datos personales (informes: {count}).',
      'Report a bug': 'Informar de un error',
      'Frequently Asked Questions (FAQ)': 'Preguntas frecuentes (FAQ)',
      'RunCyra — Bug report': 'RunCyra — Informe de error',
      'RunCyra — Support inquiry': 'RunCyra — Consulta de soporte',
      'Please describe what happened:': 'Por favor, describe qué ocurrió:',
      '--- Diagnostics (non-personal data) ---':
          '--- Diagnóstico (sin datos personales) ---',
      'Recorded session errors: {count}':
          'Errores registrados en la sesión: {count}',
      'Pending backup changes: {pending}':
          'Cambios de copia pendientes: {pending}',
      'Syncing with Strava or Garmin': 'Sincronización con Strava o Garmin',
      'Open Connected Services in Settings and select Strava or Garmin. If your token expired, tap Disconnect and re-authorize access. New workouts are downloaded automatically when you return to the app.':
          'Abre Servicios conectados en Ajustes y selecciona Strava o Garmin. Si tu token caducó, pulsa Desconectar y vuelve a autorizar el acceso. Los nuevos entrenamientos se descargan automáticamente al volver a la app.',
      'Cloud backup and data restore':
          'Copia de seguridad en la nube y restauración',
      'Your workouts and settings are encrypted and backed up to AWS when signed in with Google or Apple. When offline, changes wait in a queue and upload once connection returns.':
          'Tus entrenamientos y ajustes se guardan cifrados en AWS al iniciar sesión con Google o Apple. Sin conexión, los cambios esperan en cola y se suben al volver la conexión.',
      'Live Beacon and location sharing': 'Live Beacon y ubicación compartida',
      'A Live Beacon link can only be shared after the session upload is confirmed by the server. Privacy home zones automatically mask start and finish coordinates before sending.':
          'El enlace de Live Beacon solo se puede compartir cuando el servidor confirma la subida. Las zonas de privacidad ocultan automáticamente las coordenadas de inicio y fin.',
      'RunCyra Pro subscription and restore purchases':
          'Suscripción RunCyra Pro y restaurar compras',
      'Manage your subscription directly in the App Store or Google Play. If Pro benefits do not appear on a new device, use the Restore Purchases button on the subscription screen.':
          'Gestiona tu suscripción directamente en App Store o Google Play. Si los beneficios Pro no aparecen en un dispositivo nuevo, usa Restaurar compras en la pantalla de suscripción.',
      'Account deletion and personal data export (GDPR)':
          'Eliminación de cuenta y exportación de datos (RGPD)',
      'In Settings -> Privacy & Data (GDPR) you can export all your data to JSON or permanently delete your cloud profile and local records after biometric verification.':
          'En Ajustes -> Privacidad y datos (RGPD) puedes exportar todos tus datos a JSON o eliminar permanentemente tu perfil en la nube y registros locales tras verificación biométrica.',
      'need {coins} more': 'faltan {coins}',
      'DAILY\nDEAL': 'OFERTA\nDEL DÍA',
      'ALREADY OWNED': 'YA EN PROPIEDAD',
      'not enough coins yet': 'aún no tienes suficientes monedas',
      'GEAR POWER': 'PODER DE EQUIPO',
      'PRESTIGE': 'PRESTIGIO',
      'COINS': 'MONEDAS',
      'unlocks gear': 'desbloquea equipamiento',
      'balance': 'saldo',
      'RECOMMENDED FOR': 'RECOMENDADO PARA',
      'Athlete Focus': 'Enfoque del atleta',
      'WATCHLIST': 'EN SEGUIMIENTO',
      'How much you need to purchase': 'Cuánto te falta para comprar',
      'COLLECTION BUNDLES': 'PACKS DE COLECCIÓN',
      'Complete the set with a {discount}% discount':
          'Completa el conjunto con un {discount}% de descuento',
      'UPGRADES WITHIN REACH': 'MEJORAS A TU ALCANCE',
      'Stronger than what you currently have equipped':
          'Más fuerte que lo que tienes actualmente equipado',
      'FRESHLY UNLOCKED': 'RECIÉN DESBLOQUEADO',
      'Unlocked by your prestige — you do not own them yet':
          'Desbloqueado por tu prestigio — aún no los tienes',
      'UNLOCKING SOON': 'PRÓXIMAMENTE DESBLOQUEADO',
      'Next item requires prestige {required} — {missing} more needed':
          'El siguiente objeto requiere prestigio {required} — te faltan {missing}',
      'ARSENAL JEWELS': 'JOYAS DEL ARSENAL',
      'The rarest gear the shop offers':
          'El equipamiento más exclusivo que ofrece la tienda',
      'Missing {count} · save {savings}': 'Faltan {count} · ahorras {savings}',
      'READY TO BUY': 'LISTO PARA COMPRAR',
      'HOLO-BOUTIQUE': 'HOLO-BOUTIQUE',
      'ALL': 'TODO',
      'SPIKES': 'ZAPATILLAS DE CLAVOS',
      'SPEEDSUITS': 'TRAJES DE VELOCIDAD',
      'BIOMETRICS': 'BIOMETRÍA',
      'RECOVERY': 'RECUPERACIÓN',
      'PROTOTYPE': 'PROTOTIPO',
      'ARSENAL SPECIFICATIONS': 'ESPECIFICACIONES DE ARSENAL',
      'SPEED': 'VELOCIDAD',
      'WEIGHT': 'PESO',
      'DRAG': 'RESISTENCIA',
      'DURABILITY': 'DURABILIDAD',
      'EQUIPPED (TAP TO UNEQUIP)': 'EQUIPADO (TOCA PARA QUITAR)',
      'EQUIP FOR RACE': 'EQUIPAR PARA LA CARRERA',
      'EQUIPPED': 'EQUIPADO',
      'EQUIP': 'EQUIPAR',
      'Speed: {speed}': 'Velocidad: {speed}',
      'Equipped: {name}!': '¡Equipado: {name}!',
      'Item purchased and equipped: {name}!':
          '¡Artículo comprado y equipado: {name}!',
      'Not enough EC credits! You need {count} more EC.':
          '¡Créditos EC insuficientes! Te faltan {count} EC.',
      'Not enough diamonds! You need {count} more 💎.':
          '¡Diamantes insuficientes! Te faltan {count} 💎.',
      'Balance: {credits} EC credits': 'Saldo: {credits} créditos EC',
      'Balance: {gems} diamonds': 'Saldo: {gems} diamantes',
      'HEALTHY': 'SANO',
      'Endurance': 'Resistencia',
      'Strength': 'Fuerza',
      'Technique': 'Técnica',
      'Mental': 'Mental',
      'Energy': 'Energía',
      'Morale': 'Moral',
      'RACE': 'CARRERA',
      'TRAIN': 'ENTRENAR',
      'SHOP': 'TIENDA',
      'STATS': 'ESTADÍSTICAS',
      'Calendar': 'Calendario',
      'Sponsor': 'Patrocinador',
      'Achievements': 'Logros',
      'Full Stats': 'Estadísticas completas',
      'Daily Challenges': 'Desafíos diarios',
      'Lightning Reflex': 'Reflejo relámpago',
      'Full Send': 'A fondo',
      'Clean Start': 'Salida limpia',
      '+{xp} XP': '+{xp} XP',
      '⚡ PERSONAL BEST': '⚡ MEJOR MARCA PERSONAL',
      '🌍 WORLD RECORD': '🌍 RÉCORD MUNDIAL',
      '1st': '1.º',
      '2nd': '2.º',
      '3rd': '3.º',
      '{n}th': '{n}.º',
      'RT {time}s': 'TR {time} s',
      '+{points} pts': '+{points} pts',
      'Gym': 'Gimnasio',
      'Biomechanics Lab': 'Laboratorio biomecánico',
      'Coach Office': 'Despacho del entrenador',
      'Nutrition Center': 'Centro de nutrición',
      'Travel Office': 'Oficina de viajes',
      'Media Center': 'Centro de medios',
      'Sprint Intervals': 'Series de velocidad',
      'Tempo Run': 'Carrera continua a ritmo',
      'Weights & Gym': 'Pesas y gimnasio',
      'Technique Drills': 'Ejercicios de técnica',
      'Recovery Session': 'Sesión de recuperación',
      'Speed +60%': 'Velocidad +60 %',
      'Endurance +70%': 'Resistencia +70 %',
      'Strength +70%': 'Fuerza +70 %',
      'Technique +70%': 'Técnica +70 %',
      'All stats +5%': 'Todas las estadísticas +5 %',
      '{n} energy': '{n} de energía',
      '{n} coins': '{n} monedas',
      'Prestige Level': 'Nivel de prestigio',
      'National Rank': 'Puesto nacional',
      'Fan Count': 'Número de fans',
      'Season': 'Temporada',
      'NOTIFICATION CENTER': 'CENTRO DE NOTIFICACIONES',
      'Invitation: Zurich Diamond League':
          'Invitación: Liga de Diamante de Zúrich',
      '2 hours ago': 'Hace 2 horas',
      'You have been seeded in lane 4 of the Men\'s 100m Final.':
          'Has sido asignado a la calle 4 en la final de 100 m masculina.',
      'WADA Pass: Negative Test': 'Pasaporte WADA: Test negativo',
      'Yesterday': 'Ayer',
      'Out-of-competition test clear. Hematocrit stable at 44.2%.':
          'Control fuera de competición en regla. Hematocrito estable en 44.2%.',
      'Sponsorship Bonus Credited': 'Bonificación de patrocinio acreditada',
      '2 days ago': 'Hace 2 días',
      '+15,000 EC for achieving marketing milestone.':
          '+15.000 EC por alcanzar el hito de marketing.',
      'SPECIALIST STAFF ROSTER': 'EQUIPO TÉCNICO DE ESPECIALISTAS',
      '+24% SYNERGY': '+24% SINERGIA',
      'Head Sprint Coach': 'Entrenadora principal de velocidad',
      '+8% Explosive block start': '+8% Salida explosiva de tacos',
      'Physiotherapist & Recovery': 'Fisioterapeuta y recuperación',
      '-15% Hamstring injury risk': '-15% Riesgo de lesión en isquiotibiales',
      'Sports Nutritionist': 'Nutricionista deportiva',
      '+12% Glycogen replenishment rate':
          '+12% Velocidad de recuperación de glucógeno',
      'Biomechanics & AI Data Analyst': 'Analista de datos biomecánicos e IA',
      '+4% Flight phase efficiency': '+4% Eficiencia de la fase de vuelo',
      'WADA BIOLOGICAL PASSPORT (ABP)': 'PASAPORTE BIOLÓGICO WADA (ABP)',
      'Athlete enrolled in RTP testing registry. All biological parameters demonstrate stable physiological profile without anomalies.':
          'Atleta inscrito en el registro RTP. Todos los parámetros biológicos muestran un perfil fisiológico estable sin anomalías.',
      'HEMATOCRIT': 'HEMATOCRITO',
      'Normal: 39-50%': 'Normal: 39-50%',
      'RETICULOCYTES': 'RETICULOCITOS',
      'Normal: 0.5-1.5%': 'Normal: 0.5-1.5%',
      'OFF-SCORE': 'OFF-SCORE',
      'Normal: < 103': 'Normal: < 103',
      'Clean record generates +25% sponsorship reputation bonus on all winnings.':
          'Un historial limpio genera un bono de reputación de patrocinio del +25% en todas las ganancias.',
      'World Rank #1 • Olympic Champion':
          'Ranking mundial #1 • Campeón olímpico',
      'GENETIC & PHYSIOLOGICAL PROFILE': 'PERFIL GENÉTICO Y FISIOLÓGICO',
      'Genotype ACTN3': 'Genotipo ACTN3',
      'RR (Fast-twitch homozygote)':
          'RR (Homocigoto de fibras musculares rápidas)',
      'Fast-twitch ratio': 'Proporción de fibras rápidas',
      '78.4% Type IIx / IIa': '78.4% Tipo IIx / IIa',
      'VO2max capacity': 'Capacidad VO2max',
      '68.2 ml/kg/min': '68.2 ml/kg/min',
      'Max stride frequency': 'Frecuencia máxima de zancada',
      '4.88 Hz': '4.88 Hz',
      'CAREER HQ': 'CENTRAL DE CARRERA',
      'DNA: ACTN3 RR Fast-twitch fibers': 'ADN: Fibras rápidas ACTN3 RR',
      'NEXT MEET: ZURICH DIAMOND LEAGUE':
          'PRÓXIMO MITIN: LIGA DE DIAMANTE DE ZÚRICH',
      'Weltklasse Zurich • Men\'s 100m Final':
          'Weltklasse Zúrich • Final 100m masculina',
      'ENTER': 'ENTRAR',
      'SUPPORT TEAM': 'EQUIPO TÉCNICO',
      '4/4 Specialists': '4/4 Especialistas',
      '+24% Team synergy': '+24% Sinergia de equipo',
      'WADA PASSPORT': 'PASAPORTE WADA',
      '100% Clean': '100% Limpio',
      '+25% Sponsor bonus': '+25% Bono de patrocinador',
      'QUICK MODULE ACCESS': 'ACCESO RÁPIDO A MÓDULOS',
      'Shoe Lab': 'Laboratorio de zapatillas',
      'Holo Boutique': 'Holo Boutique',
      'Decathlon Center': 'Centro de decatlón',
      'Wealth Vault': 'Bóveda de riqueza',
      'DIAMOND': 'DIAMANTE',
      'WORLD': 'MUNDIAL',
      'CONTINENTAL': 'CONTINENTAL',
      'NATIONAL': 'NACIONAL',
      'REGIONAL': 'REGIONAL',
      'LOCAL': 'LOCAL',
      'SEMI-FINAL': 'SEMIFINAL',
      'FINAL': 'FINAL',
      'Weather: Clear': 'Despejado',
      'Weather: Rainy': 'Lluvioso',
      'Weather: Cold': 'Frío',
      'Weather: Hot & Humid': 'Caluroso y húmedo',
      'Weather: Night Session': 'Sesión nocturna',
      'Weather: Overcast': 'Nublado',
      'Weather: Windy': 'Ventoso',
      'Load': 'Carga',
      'RACE READY': 'LISTO PARA COMPETIR',
      'BELOW PEAK': 'POR DEBAJO DEL PICO',
      'LOW ENERGY': 'POCA ENERGÍA',
      'INJURED — RACE RISK': 'LESIONADO — RIESGO DE CARRERA',
      'Injury: Minor': 'Leve',
      'Injury: Moderate': 'Moderada',
      'Injury: Major': 'Grave',
      'Injury: Career-Threatening': 'Peligro para la carrera',
      'Inside/Outside — blind on bends':
          'Interior/Exterior — poca visión en curvas',
      'Prime draw — centre': 'Posición óptima — centro',
      'Mid-pack view': 'Perspectiva de mitad de grupo',
      '3D STADIUM & LANE TACTICS (LANE {lane})':
          'ESTADIO 3D Y TÁCTICA DE CALLE (CALLE {lane})',
      '3D RELAY EXCHANGE KINEMATICS': 'CINEMÁTICA 3D DE ENTREGA DE RELEVOS',
      '3D HURDLE CLEARANCE KINEMATICS': 'CINEMÁTICA 3D DE PASO DE VALLAS',
      '3D OLYMPIC STADIUM & LANE TACTICS (LANE {lane})':
          'ESTADIO OLÍMPICO 3D Y TÁCTICA DE CALLE {lane}',
      '3D RELAY EXCHANGE ZONE & SPRINT KINEMATICS':
          'ZONA DE ENTREGA 3D Y CINEMÁTICA DE RELEVOS',
      '3D HURDLE TRAJECTORY & FLIGHT KINEMATICS':
          'TRAYECTORIA 3D Y CINEMÁTICA DE VUELO DE VALLAS',
      'Energy below 50 — expect a significant performance penalty.':
          'Energía por debajo de 50: espera una penalización significativa de rendimiento.',
      'Energy below 50 — expect a mild performance penalty.':
          'Energía por debajo de 50: espera una penalización leve de rendimiento.',
      'Overtraining load detected — muscles are fatigued.':
          'Sobrecarga de entrenamiento detectada: músculos fatigados.',
      'Tailwind of +{wind} m/s — great for fast times, times may be wind-assisted.':
          'Viento a favor de +{wind} m/s: ideal para tiempos rápidos, pueden tener ayuda del viento.',
      'Headwind of {wind} m/s — expect slower times than usual.':
          'Viento en contra de {wind} m/s: espera tiempos más lentos de lo habitual.',
      'This is {round} — top 2 qualify. Give it everything!':
          'Esta es {round}: se clasifican los 2 primeros. ¡Dalo todo!',
      'Racing while injured carries re-injury risk. Consider resting.':
          'Competir lesionado conlleva riesgo de recaída. Considera descansar.',
      '100m Sprint': '100m lisos',
      'Long Jump': 'Salto de longitud',
      'Shot Put': 'Lanzamiento de peso',
      'High Jump': 'Salto de altura',
      '400m Dash': '400m lisos',
      '110m Hurdles': '110m vallas',
      'Discus Throw': 'Lanzamiento de disco',
      'Pole Vault': 'Salto con pértiga',
      'Javelin Throw': 'Lanzamiento de jabalina',
      '1500m Run': '1500m lisos',
      '100m Hurdles': '100m vallas',
      '200m Dash': '200m lisos',
      '800m Run': '800m lisos',
      'Loaded historic profile: {title}': 'Perfil histórico cargado: {title}',
      'Enter mark in ({unit}):': 'Introduce nueva marca en ({unit}):',
      'e.g. 10.45 or 4:18.20': 'ej. 10.45 o 4:18.20',
      'e.g. 7.85': 'ej. 7.85',
      'Projected points:': 'Puntos proyectados:',
      '{pts} pts': '{pts} pts',
      'Save Result': 'Guardar resultado',
      'CHAMPIONSHIP DECATHLON': 'DECATLÓN DE CAMPEONATO',
      'CHAMPIONSHIP HEPTATHLON': 'HEPTATLÓN DE CAMPEONATO',
      'Historic Presets': 'Preajustes históricos',
      'Decathlon (Men · 10 events)': 'Decatlón (Hombres · 10 pruebas)',
      'Heptathlon (Women · 7 events)': 'Heptatlón (Mujeres · 7 pruebas)',
      'TOTAL SCORE (WORLD ATHLETICS)': 'PUNTUACIÓN TOTAL (WORLD ATHLETICS)',
      'DAY 1': 'DÍA 1',
      'DAY 2': 'DÍA 2',
      '{pct}% of total': '{pct}% del total',
      'Target of {target} pts is already surpassed by current marks!':
          '¡El objetivo de {target} pts ya se ha superado con las marcas actuales!',
      'Target of {target} pts is reached ahead of schedule!':
          '¡La meta de {target} pts se ha alcanzado con antelación!',
      'To surpass {target} pts, you need {mark} or faster in the final {event}.':
          'Para superar los {target} pts, necesitas una marca de {mark} o más rápida en los {event} finales.',
      'TARGET POINT PROJECTION': 'PROYECCIÓN DE PUNTUACIÓN OBJETIVO',
      'COMBINED EVENTS BALANCE DIAGNOSTICS':
          'DIAGNÓSTICO DE EQUILIBRIO EN PRUEBAS COMBINADAS',
      'Track & Hurdles': 'Carreras y Vallas',
      'Jumps': 'Saltos',
      'Throws': 'Lanzamientos',
      '3D JUMP KINEMATICS & BALLISTICS': 'CINEMÁTICA Y BALÍSTICA 3D DE SALTOS',
      'Simulate center of mass, crossbar clearance, mat impact, and kinetic energy':
          'Simula curva de centro de gravedad, paso de listón, caída y energía cinética',
      'DAY 1: PERFORMANCES & POINTS': 'DÍA 1: MARCAS Y PUNTOS',
      'DAY 2: PERFORMANCES & POINTS': 'DÍA 2: MARCAS Y PUNTOS',
      'Subtotal: {pts} pts': 'Subtotal: {pts} pts',
      'Mark: {mark}': 'Marca: {mark}',
      '3D Event Biomechanics': 'Biomecánica 3D de la prueba',
      '3D BALLISTIC TRAJECTORY: {event}': 'TRAYECTORIA BALÍSTICA 3D: {event}',
      'Historic Profiles & Combined Benchmarks':
          'Perfiles históricos y puntos de referencia combinados',
      '9,026 pts (First human in history over 9,000 pts)':
          '9.026 pts (Primer atleta de la historia por encima de 9.000 pts)',
      '9,039 pts (Olympic record and sprint dominance)':
          '9.039 pts (Récord olímpico y dominio en sprints)',
      '7,013 pts (Peak women\'s heptathlon)':
          '7.013 pts (Cúspide del heptatlón femenino)',
      'SHOE LAB & CARBON FORGE': 'LABORATORIO DE ZAPATILLAS Y FORJA DE CARBONO',
      'Carbon plate rigidity: {pct}%': 'Rigidez de placa de carbono: {pct}%',
      'ENERGY RETURN': 'RETORNO DE ENERGÍA',
      'SPIKE PINS': 'CLAVOS',
      'CARBON PLATE RIGIDITY': 'RIGIDEZ DE PLACA DE CARBONO',
      'SPIKE PIN CONFIGURATION': 'CONFIGURACIÓN DE CLAVOS',
      '3D FOOT STRIKE & OUTSOLE BIOMECHANICS':
          'BIOMECÁNICA 3D DE PISADA Y SUELA',
      'STRIKE MAP': 'MAPA DE PISADA',
      '3D EXPLODED MODEL': 'MODELO 3D EXPLOSIONADO',
      'Prototype "{name}" has been forged for competition!':
          '¡El prototipo "{name}" ha sido forjado para competir!',
      'FORGE CUSTOM SPIKES': 'FORJAR ZAPATILLAS PERSONALIZADAS',
      'Ceramic Pyramid (6mm Dry)': 'Pirámide cerámica (6 mm seco)',
      'Steel Needle (9mm Wet)': 'Aguja de acero (9 mm mojado)',
      'Titanium OmniShark (7mm Spring)': 'OmniShark de titanio (7 mm elástico)',
      'Cross Country (12mm Mud)': 'Cross Country (12 mm barro)',
      '{completed} / {total} MEETS COMPLETED':
          '{completed} / {total} MÍTINES COMPLETADOS',
      'Rest Week': 'Semana de descanso',
      'ROUND': 'RONDA',
      'EVENT': 'PRUEBA',
      'WEEK': 'SEMANA',
      'ATHLETE STATISTICS': 'ESTADÍSTICAS DEL ATLETA',
      'Statistics reflect the living performance identity of your athlete. Every second and watt from real training counts here.':
          'Las estadísticas reflejan la identidad de rendimiento de tu atleta. Cada segundo y vatio del entrenamiento real cuenta.',
      '#{rank} National': '#{rank} nacional',
      '{count} Fans': '{count} seguidores',
      'ABILITY PROFILE': 'PERFIL DE HABILIDADES',
      'SKILL LEVELS & EXPERIENCE': 'NIVELES DE HABILIDAD Y EXPERIENCIA',
      'PERSONAL BESTS': 'MEJORES MARCAS PERSONALES',
      'TIME / MARK': 'TIEMPO / MARCA',
      'CAREER TOTALS': 'TOTALES DE CARRERA',
      'Races': 'Carreras',
      'Wins': 'Victorias',
      'Podiums': 'Podios',
      'National': 'Nacional',
      'World': 'Mundial',
      'Fans': 'Seguidores',
      '3D MUSCLE ATLAS & GYM BREAKDOWN':
          'ATLAS MUSCULAR 3D Y ANÁLISIS DE GIMNASIO',
      '3D muscle breakdown, real-time activation, MyGrowth academy & exercise biomechanics.':
          'Desglose muscular 3D, activación en tiempo real, academia MyGrowth y biomecánica de ejercicios.',
      'OPEN': 'ABRIR',
      '3D START BLOCKS & REACTION TIME':
          'TACOS DE SALIDA 3D Y TIEMPO DE REACCIÓN',
      'Pedal angle setup, strain gauge force in blocks & reaction start.':
          'Ajuste del ángulo de pedales, fuerza extensométrica en tacos y salida de reacción.',
      'TEST': 'PROBAR',
      '3D OLYMPIC START BLOCKS & REACTION RIG':
          'TACOS DE SALIDA OLÍMPICOS 3D Y RIG DE REACCIÓN',
      'INJURY!': '¡LESIÓN!',
      'SESSION COMPLETE': 'SESIÓN COMPLETADA',
      'Physio & Recovery': 'Fisio y recuperación',
      'Race Simulation': 'Simulación de carrera',
      'High-intensity 30m × 10 repeats on the track. Peak speed stimulus.':
          '10 repeticiones de 30 m a alta intensidad en pista. Estímulo de velocidad máxima.',
      '30-minute aerobic run at 75% effort. Builds race endurance.':
          'Carrera aeróbica de 30 minutos al 75% de esfuerzo. Desarrolla resistencia de carrera.',
      'Lower body compound lifts (squats, power cleans, deadlifts).':
          'Ejercicios compuestos del tren inferior (sentadillas, cargadas, peso muerto).',
      'A/B drills, wicket runs, block starts with coach feedback.':
          'Ejercicios A/B, paso de vallas bajas y salidas de tacos con corrección del entrenador.',
      'Deep tissue massage and cryotherapy. Restores morale and reduces injury risk.':
          'Masaje de tejido profundo y crioterapia. Restaura la moral y reduce el riesgo de lesión.',
      'Full race effort with video analysis. Balanced gains across all stats.':
          'Esfuerzo de carrera completa con videoanálisis. Ganancias equilibradas en todos los atributos.',
      '+{energy} energy': '+{energy} energía',
      '-{energy} energy': '-{energy} energía',
      '+{risk}% risk': '+{risk} % de riesgo',
      '{risk}% risk': '{risk} % de riesgo',
      'AVAILABLE DEALS': 'CONTRATOS DISPONIBLES',
      'No Sponsor': 'Sin patrocinador',
      '+{coins}🪙/week': '+{coins} 🪙/semana',
      'Common equipment only': 'Solo equipamiento común',
      'Rare equipment access': 'Acceso a equipamiento raro',
      'Epic + Championship equipment': 'Equipamiento épico y de campeonato',
      'A local athletics equipment company. Good first deal to kickstart your profile.':
          'Empresa local de equipamiento atlético. Buen primer contrato para impulsar tu perfil.',
      'A recognised national brand. Media coverage and better gear included.':
          'Marca nacional reconocida. Cobertura mediática y mejor equipamiento incluidos.',
      'Elite global sponsorship. Championship gear, media tours, full backing.':
          'Patrocinio global de élite. Equipamiento de campeonato, giras de medios y respaldo total.',
      '{fans} fans': '{fans} seguidores',
      'PROMOTED': 'ASCENDIDO',
      'RELEGATED': 'DESCENDIDO',
      'Moving up to {tier}': 'Ascenso a {tier}',
      'Dropping to {tier}': 'Descenso a {tier}',
      'Staying in {tier}': 'Permanencia en {tier}',
      'SEASON STATS': 'ESTADÍSTICAS DE LA TEMPORADA',
      'MEETS': 'MÍTINES',
      'PODIUMS': 'PODIOS',
      'FANS GAINED': 'SEGUIDORES GANADOS',
      'PB SET': 'NUEVA MP',
      'NEXT TIER': 'SIGUIENTE NIVEL',
      'YES': 'SÍ',
      'NO': 'NO',
      'SEASON BONUSES': 'BONIFICACIONES DE TEMPORADA',
      'Coin Bonus': 'Bonificación de monedas',
      'Promotion Bonus': 'Bonificación por ascenso',
      '+50% XP applied': '+50% XP aplicado',
      'of {total}': 'de {total}',
      'PEAK SPEED': 'VELOCIDAD MÁXIMA',
      'LEGAL': 'REGLAMENTARIO',
      'ILLEGAL': 'NO REGLAMENTARIO',
      'NATIONAL RANK': 'RANKING NACIONAL',
      'WORLD RANK': 'RANKING MUNDIAL',
      'RANKING PTS': 'PTS DE RANKING',
      'GAINS': 'GANANCIAS',
      'LEVEL UPS': 'MEJORAS DE NIVEL',
      'SLIT-SCAN 1000 FPS': 'SLIT-SCAN 1000 FPS',
      'HEAVY SOIL TRACK': 'PISTA DE TIERRA PESADA',
      'LIGHT CLAY SCUFF': 'ROCE LIGERO DE ARCILLA',
      'Aero Drag Penalty': 'Penalización aerodinámica',
      'Fabric Wear Factor': 'Desgaste de tela',
      'Spike Scuffs': 'Rozaduras de clavos',
      '{count} count': '{count} marcas',
      'DIVISION RIVALS': 'RIVALES DE DIVISIÓN',
      'Complete your first meet to unlock division rivals.':
          'Completa tu primera competición para desbloquear rivales de división.',
      'No division rivals yet. Complete a meet to spark personal rivalries.':
          'Aún no hay rivales en la división. Compite en una reunión para desatar la rivalidad.',
      '{name} is your closest rival in {event}. Track your head-to-head times and point gap.':
          '{name} es tu rival más cercano en {event}. Sigue los tiempos frente a frente y la distancia de puntos.',
      '{n} rival|{n} rivals': '{n} rival|{n} rivales',
      '{n} win|{n} wins': '{n} victoria|{n} victorias',
      'WINS': 'VICTORIAS',
      'Leading by {gap}': 'Lideras por {gap}',
      'Trailing by {gap}': 'Atrás por {gap}',
      'Rankings are calculated from personal bests against World Athletics standards. Wind-assisted marks are excluded.':
          'Las clasificaciones se calculan a partir de marcas personales según World Athletics. Se excluyen registros con viento a favor excesivo.',
      '{wins} wins · #{rank} National': '{wins} victorias · #{rank} Nacional',
      '-{gap}s lead': '-{gap}s ventaja',
      '+{gap}s behind': '+{gap}s detrás',
      'Rank #{pos} in division · #{rank} National':
          'Posición #{pos} en división · #{rank} Nacional',
      'PERSONAL BEST (PB)': 'MEJOR MARCA PERSONAL (PB)',
      'SEASON WINS': 'VICTORIAS DE TEMPORADA',
      'RIVALRY HEAT': 'INTENSIDAD DE RIVALIDAD',
      'Quads (Thighs)': 'Cuádriceps (Muslos)',
      'Accumulated stress from hill sprints and interval reps.':
          'Estrés acumulado por cuestas y series fraccionadas.',
      'Hamstrings': 'Isquiotibiales',
      'Tightness from high-velocity sprints and rapid deceleration.':
          'Tensión por sprints a máxima velocidad y desaceleraciones.',
      'Calf Muscles': 'Músculos de la pantorrilla',
      'Stiffness from cadence drills and light tempo runs.':
          'Rigidez por ejercicios de cadencia y ritmos controlados.',
      'Achilles Tendons': 'Tendones de Aquiles',
      'Critical overload zone from transitioning to carbon-plated spikes.':
          'Zona crítica de sobrecarga por transición a clavos de carbono.',
      'INHALE': 'INHALAR',
      'SLOW INHALE...': 'INHALA LENTO...',
      'PREPARE TO EXHALE': 'PREPÁRATE PARA EXHALAR',
      'HOLD DURING EXHALE': 'MANTÉN AL EXHALAR',
      'EXHALE & RELEASE!': '¡EXHALA Y LIBERA!',
      'MAINTAIN TENSION': 'MANTÉN LA PRESIÓN',
      'Treatment successful! {muscle} released. Injury risk reduced by 15%!':
          '¡Tratamiento exitoso! {muscle} aliviado. ¡Riesgo de lesión reducido en 15%!',
      'PHYSIO REHAB CENTER': 'CENTRO DE REHABILITACIÓN FISIO',
      'ATHLETE ANATOMICAL MAP': 'MAPA ANATÓMICO DEL ATLETA',
      'Tap any muscle zone above to begin targeted massage therapy.':
          'Toca cualquier zona muscular arriba para comenzar la terapia de masaje.',
      'PHYSIO & MUSCLE RELEASE': 'FISIO Y DESCARGA MUSCULAR',
      'Acute muscle tension:': 'Tensión muscular aguda:',
      'MUSCLE FULLY REHABILITATED!': '¡MÚSCULO COMPLETAMENTE RECUPERADO!',
      'Excellent recovery. You can select another tense muscle from the map.':
          'Excelente recuperación. Puedes seleccionar otro músculo cargado en el mapa.',
      'Ready for Massage Therapy': 'Listo para la terapia de masaje',
      'Synchronize your breath with targeted pressure strokes to flush accumulated lactic acid.':
          'Sincroniza tu respiración con pulsaciones de presión para drenar el ácido láctico acumulado.',
      'START TREATMENT': 'INICIAR TRATAMIENTO',
      'TAP IN RELEASE ZONE (EXHALE)': 'TOCA EN LA ZONA DE LIBERACIÓN (EXHALAR)',
      'P2P Wager Duels': 'Duelos de Apuestas P2P',
      'SOCIALFI 3.0 & P2P WAGER DUELS': 'SOCIALFI 3.0 & DUELOS DE APUESTAS P2P',
      'Challenge community rivals to GET token wager duels. To eliminate cheating, every completed race undergoes military-grade cryptographic anti-cheat telemetry verification.':
          'Desafía a rivales de la comunidad a duelos de apuestas con tokens GET. Para erradicar trampas, cada carrera final pasa por una verificación criptográfica de telemetría militar.',
      'ACTIVE DUELS': 'DUELOS ACTIVOS',
      'COINS WON': 'MONEDAS GANADAS',
      'ANTI-CHEAT SCORE': 'PUNTUACIÓN ANTI-TRAMPAS',
      'ACTIVE DUELS & WAGERS': 'DUELOS Y APUESTAS ACTIVAS',
      'Distance: {distance} | Metric: {metric}':
          'Distancia: {distance} | Métrica: {metric}',
      'CHALLENGE STATUS': 'ESTADO DEL DESAFÍO',
      'Awaiting your confirmation': 'Esperando tu confirmación de resultado',
      'Opponent completed race': 'El oponente completó la carrera',
      'Awaiting your race': 'Esperando tu carrera',
      'Unconfirmed': 'Sin confirmar',
      'VERIFY & EVALUATE': 'VERIFICAR Y EVALUAR',
      'NOT RUN YET': 'AÚN NO CORRIDO',
      'ANTI-CHEAT TELEMETRY AUDIT': 'AUDITORÍA DE TELEMETRÍA ANTI-TRAMPAS',
      'Verifying route, cadence, and GPS satellite consistency for the duel with {opponent}.':
          'Verificando ruta, cadencia y consistencia de satélites GPS para el duelo con {opponent}.',
      'DUEL VERIFIED SUCCESSFULLY': 'DUELO VERIFICADO CON ÉXITO',
      'Cryptographic telemetry for {opponent} and your performance has been 100% verified with zero anomalies.':
          'La telemetría criptográfica para {opponent} y tu propio rendimiento se validó al 100% sin anomalías.',
      'Route distance:': 'Distancia de ruta:',
      'Your time (Verified):': 'Tu tiempo (Verificado):',
      'WAGER PAYOUT:': 'PAGO DE APUESTA:',
      'CLAIM PAYOUT & CLOSE': 'RECLAMAR PAGO Y CERRAR',
      'Time (Pace)': 'Tiempo (Ritmo)',
      'Elevation Gain': 'Desnivel positivo',
      'Max Speed': 'Velocidad máxima',
      'DIAMOND LEAGUE CIRCUIT': 'CIRCUITO DE LA LIGA DE DIAMANTE',
      'DIAMOND TROPHY RACE': 'CARRERA POR EL TROFEO DE DIAMANTE',
      'QUALIFIED FOR BRUSSELS FINAL ({pts} PTS)':
          'CLASIFICADO A LA FINAL DE BRUSELAS ({pts} PTS)',
      '{pts} pts needed to qualify': 'Faltan {pts} pts para clasificar',
      'SEASON MEETS': 'MÍTINES DE LA TEMPORADA',
      'UPCOMING': 'PRÓXIMAMENTE',
      'Recovered Energy': 'Energía recuperada',
      '{current}/100 energy now': '{current}/100 energía ahora',
      'Sponsor Payout': 'Pago de patrocinador',
      'Weekly contract earnings': 'Ingresos por contratos semanales',
      'Training Progress': 'Progreso de entrenamiento',
      'Your athlete kept training': 'Tu atleta siguió entrenando',
      'Injury Healed': 'Lesión curada',
      'Fully recovered and ready': 'Totalmente recuperado y listo',
      'Injury Treatment': 'Tratamiento de lesión',
      'Recovery continued while away':
          'La recuperación continuó durante la ausencia',
      'Fan Base': 'Base de seguidores',
      '{total} total fans': '{total} seguidores en total',
      'Weeks Advanced': 'Semanas avanzadas',
      'Currently in Week {week} of season':
          'Actualmente en la semana {week} de la temporada',
      'Less than an hour': 'Menos de una hora',
      '{n} hour|{n} hours': '{n} hora|{n} horas',
      '{n} day|{n} days': '{n} día|{n} días',
      'CONTINUE': 'CONTINUAR',
      'QUANTUM DUELS AGAINST YOUR BEST SELF':
          'DUELOS CUÁNTICOS CONTRA TU MEJOR VERSIÓN',
      'Holographic shadow duel lets you race real-time against your Personal Best (PB) ghost or an AI-generated pacer.':
          'El duelo de sombra holográfica te permite competir en tiempo real contra el fantasma de tu mejor marca (PB) o una liebre de IA.',
      'HOLOGRAPHIC DUEL COCKPIT': 'CABINA DE DUELO HOLOGRÁFICA',
      'READY': 'LISTO',
      'LIVE BATTLE': 'BATALLA EN VIVO',
      'GAP TO SHADOW': 'DIFERENCIA CON LA SOMBRA',
      'DUEL TIME: {time}': 'TIEMPO DE DUELO: {time}',
      'DUEL SPEED CONTROL PANEL (SIMULATION)':
          'PANEL DE CONTROL DE VELOCIDAD DE DUELO (SIMULACIÓN)',
      'Adjust your running speed and cadence to test shadow reactions and cyber coach feedback.':
          'Ajusta tu velocidad de carrera y cadencia para probar las reacciones de la sombra y los comentarios del cibercóach.',
      'Your Running Speed': 'Tu velocidad de carrera',
      'AI Shadow Speed (PB)': 'Velocidad de sombra IA (PB)',
      'CYBERNETIC COACH - AUDIO TELEMETRY LOG':
          'ENTRENADOR CIBERNÉTICO - REGISTRO DE TELEMETRÍA DE AUDIO',
      'END SHADOW DUEL': 'TERMINAR DUELO DE SOMBRA',
      'ACTIVATE HOLOGRAM & START': 'ACTIVAR HOLOGRAMA Y EMPEZAR',
      '🤖 CYBER COACH: Run started! AI shadow holds strict 4:41/km pace.':
          '🤖 CIBERENTRENADOR: ¡Carrera iniciada! La sombra IA mantiene un ritmo estricto de 4:41/km.',
      '🤖 CYBER COACH: Personal best (PB) hologram activated!':
          '🤖 CIBERENTRENADOR: ¡Holograma de mejor marca personal (PB) activado!',
      '🤖 COACH: Trailing by {meters}m! Increase cadence to 182, drive with knees and align aerodynamically.':
          '🤖 ENTRENADOR: ¡Vas perdiendo por {meters}m! Sube la cadencia a 182, empuja con las rodillas y alinéate aerodinámicamente.',
      '🤖 COACH: Excellent, shadow in sight! Surge by 0.5 km/h to break its lactate threshold.':
          '🤖 ENTRENADOR: ¡Excelente, sombra a la vista! Acelera 0.5 km/h para romper su umbral de lactato.',
      '🤖 COACH: Incredible! Leading by {meters}m. Hold the rhythm, your anaerobic zone is stable.':
          '🤖 ENTRENADOR: ¡Increíble! Lideras por {meters}m. Mantén el ritmo, tu zona anaeróbica es estable.',
      '🤖 COACH: Running stride for stride! Mental grit will decide the final kilometer.':
          '🤖 ENTRENADOR: ¡Corriendo zancada a zancada! La fortaleza mental decidirá el último kilómetro.',
      'EKG Guild Boss Raid': 'Incursión de Jefe de Gremio ECG',
      'CARDIO GUILD RAID ARENA': 'ARENA DE INCURSIÓN DE GREMIO CARDIO',
      'Defeat cybernetic bosses with cooperative training. Zone 5 running (anaerobic threshold) triggers Critical Strikes. Monitor live ECG telemetry from guild runners.':
          'Derrota a jefes cibernéticos con entrenamiento cooperativo. Correr en Zona 5 (umbral anaeróbico) desata golpes críticos. Monitorea la telemetría ECG en vivo de los corredores.',
      'EXECUTE MANUAL RUNNER STRIKE': 'EJECUTAR ATAQUE MANUAL DE CORREDOR',
      'GUILD LIVE TELEMETRY (ECG PULSES)':
          'TELEMETRÍA EN VIVO DEL GREMIO (PULSOS ECG)',
      'WEEKEND GUILD RAID': 'INCURSIÓN DE GREMIO DE FIN DE SEMANA',
      'SMOG DRAGON (CYBERNETIC)': 'DRAGÓN DE HUMO (CIBERNÉTICO)',
      'Remaining HP: {curr} / {max}': 'HP restante: {curr} / {max}',
      'BOSS HEALTH POOL:': 'SALUD TOTAL DEL JEFE:',
      '{name} CRIT! -{dmg}': '¡CRÍTICO DE {name}! -{dmg}',
      'BOSS RESET - REVIVED!': '¡REINICIO DE JEFE - REVIVIDO!',
      'YOUR RUN STRIKE! -{dmg}': '¡TU GOLPE DE CARRERA! -{dmg}',
      'ZONE {zone}': 'ZONA {zone}',
      'Damage: {dmg} DMG': 'Daño: {dmg} DMG',
      'Me (Runner)': 'Yo (Corredor)',
      '3D Guild Fortress': 'Fortaleza de Gremio 3D',
      'CYBERNETIC HAVEN & GUILD COOPERATION':
          'REFUGIO CIBERNÉTICO Y COOPERACIÓN DE GREMIO',
      'Your guild fortress is powered by total team kilometers. Donate your Stamina points to upgrade defensive and financial structures.':
          'Tu fortaleza de gremio se alimenta de los kilómetros totales del equipo. Dona tus puntos de Stamina para mejorar estructuras defensivas y financieras.',
      'GUILD BASE TACTICAL GRID': 'CUADRÍCULA TÁCTICA DE LA BASE DEL GREMIO',
      'CAMPUS LEVEL: V': 'NIVEL DE CAMPUS: V',
      'Tap any structure on the grid to inspect and upgrade':
          'Toca cualquier estructura en la cuadrícula para inspeccionarla y mejorarla',
      'MY STAMINA POINTS': 'MIS PUNTOS DE STAMINA',
      'GUILD KILOMETERS': 'KILÓMETROS DEL GREMIO',
      'COMMAND TERMINAL: {name}': 'TERMINAL DE COMANDO: {name}',
      'LEVEL': 'NIVEL',
      'Structure upgrade cost': 'Coste de mejora de estructura',
      '{cost} Stamina points': '{cost} puntos de Stamina',
      'UPGRADE': 'MEJORAR',
      '🏰 Structure {name} upgraded to Level {level}!':
          '🏰 ¡Estructura {name} mejorada al nivel {level}!',
      '⚠️ Insufficient Stamina points to upgrade this structure!':
          '⚠️ ¡Puntos de Stamina insuficientes para mejorar esta estructura!',
      'Cryo-Chamber (Recovery)': 'Cámara de crioterapia (Recuperación)',
      'Accelerates muscle HRV recovery by 15% after heavy workouts.':
          'Acelera la recuperación del VFC muscular en un 15% tras entrenamientos intensos.',
      'Cardio Pulse Generator': 'Generador de pulsos de cardio',
      'Multiplies guild XP earned during aerobic running by 1.25x.':
          'Multiplica los PX de gremio obtenidos en carrera aeróbica por 1.25x.',
      'Anti-Cheat Gate': 'Puerta antitrampas',
      'Encrypts duel telemetry logs with HMAC-SHA256 algorithms.':
          'Cifra los registros de telemetría de duelos con algoritmos HMAC-SHA256.',
      'GET Dividend Vault': 'Bóveda de dividendos GET',
      'Pays weekly dividends from conquered AR districts to all members.':
          'Paga dividendos semanales de distritos RA conquistados a todos los miembros.',
      'Escape from Abel Settlement': 'Escape del Asentamiento Abel',
      'Sci-fi interval sprint. Escape from a pack of cybernetic wolves in a radioactive wasteland.':
          'Sprint de intervalos de ciencia ficción. Escapa de una manada de lobos cibernéticos en un páramo radiactivo.',
      'Marsonaut 2026': 'Marsonauta 2026',
      'Rhythm run on Mars. Maintain a steady cadence to optimize exoskeleton oxygen reserves.':
          'Carrera de ritmo en Marte. Mantén una cadencia estable para optimizar las reservas de oxígeno del exoesqueleto.',
      'Lactate Shadow': 'Sombra de Lactato',
      'Endurance pursuit race. Run at the fatigue threshold and shake off the ghost of your own personal record.':
          'Carrera de persecución de resistencia. Corre al umbral de fatiga y sacúdete el fantasma de tu propia marca personal.',
      'Hard': 'Difícil',
      'Medium': 'Medio',
      'Easy': 'Fácil',
      'Adventure completed! You earned +250 XP and +15 Morale!':
          '¡Aventura completada! ¡Ganas +250 PX y +15 de Moral!',
      'CRISIS! CYBER-WOLVES ARE CLOSING IN! Keep cadence above {targetBpm} and sprint!':
          '¡CRISIS! ¡LOS CIBERLOBOS SE ACERCAN! ¡Mantén la cadencia por encima de {targetBpm} y sprinta!',
      'You were captured! Combo multiplier lost.':
          '¡Fuiste capturado! Multiplicador de combo perdido.',
      'Escape successful! Bonus +1500 points!':
          '¡Escape exitoso! ¡Bono de +1500 puntos!',
      'MISS!': '¡FALLO!',
      'PERFECT!': '¡PERFECTO!',
      'GREAT!': '¡GENIAL!',
      'GOOD!': '¡BIEN!',
      'Score: {score}': 'Puntuación: {score}',
      '{duration} min': '{duration} min',
      'Select Story': 'Seleccionar historia',
      'Story broadcast active': 'Transmisión de historia activa',
      'Player ready': 'Reproductor listo',
      'STOP RUN': 'DETENER CARRERA',
      'START ADVENTURE': 'INICIAR AVENTURA',
      'CYBER-WOLVES IN RANGE!': '¡CIBERLOBOS AL ALCANCE!',
      '{distance}m from you': '{distance}m de ti',
      'Your speed: {speed} m/s': 'Tu velocidad: {speed} m/s',
      'SPRINT! Quick Tap': '¡SPRINT! Toque rápido',
      'CADENCE EXERGAMING TRACK': 'PISTA DE EXERGAMING DE CADENCIA',
      'Start the adventure and tap to the rhythm of your strides!':
          '¡Inicia la aventura y toca al ritmo de tus zancadas!',
      'Park Stromovka (Prague)': 'Parque Stromovka (Praga)',
      'Quantum Cheetahs': 'Guepardos Cuánticos',
      'Medium (Zone 3)': 'Medio (Zona 3)',
      'Letna Parks (Prague)': 'Parques de Letná (Praga)',
      'Cybernetic Wolves': 'Lobos Cibernéticos',
      'Hard (Zone 4)': 'Difícil (Zona 4)',
      'Luzanky Park (Brno)': 'Parque Lužánky (Brno)',
      'Solar Raptors': 'Solar Raptors',
      'Easy (Zone 2)': 'Fácil (Zona 2)',
      'My Academy': 'Mi Academia',
      '🛑 Strain workout was interrupted. Sector was not conquered.':
          '🛑 El entrenamiento de esfuerzo fue interrumpido. El sector no fue conquistado.',
      '🏁 Workout completed! Sector weakened. You can now claim control!':
          '🏁 ¡Entrenamiento completado! Sector debilitado. ¡Ahora puedes tomar el control!',
      'SECTOR CONQUERED!': '¡SECTOR CONQUISTADO!',
      'Tactical assault in {name} completed successfully. The sector is now fully under your running academy control!':
          '¡Asalto táctico en el parque {name} completado con éxito. ¡El sector ahora está bajo control de tu academia de carrera!',
      'GAME PRESTIGE': 'PRESTIGIO DE JUEGO',
      'GET COINS': 'MONEDAS GET',
      'GEOLOCATION GUILD DISTRICT CONQUEST':
          'CONQUISTA DE DISTRITO DE GREMIO POR GEOLOCALIZACIÓN',
      'Run in selected city parks to claim points for your guild. The guild with the highest weekly strain index claims control and receives dividends.':
          'Corre en parques urbanos seleccionados para otorgar puntos a tu gremio. El gremio con el índice de esfuerzo semanal más alto asume el control y reparte dividendos.',
      'CONTROLLED BY: {guild}': 'CONTROLADO POR: {guild}',
      'Sector A: Entry': 'Sector A: Entrada',
      'Sector B: Center': 'Sector B: Centro',
      'Sector C: Runout': 'Sector C: Salida',
      'LIVE PHYSIOLOGICAL TELEMETRY': 'TELEMETRÍA FISIOLÓGICA EN VIVO',
      'RUN SIMULATION': 'SIMULACIÓN DE CARRERA',
      'WORKOUT ENDED': 'ENTRENAMIENTO FINALIZADO',
      'Distance Covered': 'Distancia recorrida',
      'Workout Duration': 'Duración del entrenamiento',
      'Current Heart Rate': 'Frecuencia cardíaca actual',
      'Mechanical Power': 'Potencia mecánica',
      'BIOCHEM FUSION (FLOWBIO + LINGO SYNC)':
          'FUSIÓN BIOQUÍMICA (FLOWBIO + LINGO SYNC)',
      'Estimated sodium sweat loss: {sweat} ml • Glycogen consumed: {glycogen} g':
          'Pérdida estimada de sodio en sudor: {sweat} ml • Glucógeno consumido: {glycogen} g',
      'Sector control share:': 'Participación en el control del sector:',
      'DIVIDEND POOL': 'FONDO DE DIVIDENDOS',
      'RUNNERS IN SECTOR': 'CORREDORES EN EL SECTOR',
      'ROUTE DIFFICULTY': 'DIFICULTAD DE LA RUTA',
      'STOP RUN IN PARK': 'DETENER CARRERA DE ESFUERZO EN PARQUE',
      'START STRAIN RUN SIMULATOR': 'INICIAR SIMULADOR DE CARRERA DE ESFUERZO',
      'CONSOLIDATE & CLAIM SECTOR': 'CONSOLIDAR Y RECLAMAR SECTOR',
      'SECTOR CONQUERED BY YOUR ACADEMY': 'SECTOR CONQUISTADO POR TU ACADEMIA',
      '⚠️ ALARM: Solar Raptors launched a massive strain attack on Letna Park!':
          '⚠️ ALERTA: ¡Solar Raptors han lanzado un ataque de esfuerzo masivo en el Parque Letná!',
      '⚡ ANOMALY: Double GET reward detected in Stromovka Park for 2 hours!':
          '⚡ ANOMALÍA: ¡Recompensa doble de GET detectada en el Parque Stromovka durante 2 horas!',
      '🛡️ DEFENSE: Quantum Shield of Quantum Cheetahs in Luzanky stabilized at 100%.':
          '🛡️ DEFENSA: Escudo Cuántico de los Guepardos Cuánticos en Lužánky estabilizado al 100%.',
      '🤖 TELEMETRY: NeonStrider contributed 24.8 km to operation Mitochondrial Overload.':
          '🤖 TELEMETRÍA: NeonStrider contribuyó 24.8 km a la operación Sobrecarga Mitocondrial.',
      '☠️ SYSTEM: Lactate breakdown detected in sector C of Letna battlefield.':
          '☠️ SISTEMA: Descomposición de lactato detectada en el sector C del campo de batalla de Letná.',
      'STRAIN INJECTED! Your biometric data has been credited to the syndicate reactor.':
          '🚀 ¡CARGA INYECTADA! Tus datos biométricos se han acreditado al reactor del sindicato.',
      'Insufficient strain Stamina for airdrop! Run more in the field.':
          '⚠️ ¡Resistencia insuficiente para el lanzamiento! Corre más en el terreno.',
      'Insufficient GET tokens to deploy this equipment!':
          '⚠️ ¡Tokens GET insuficientes para desplegar este equipo!',
      'EQUIPMENT DEPLOYED: {item} guards sector {park}.':
          '📡 EQUIPO DESPLEGADO: {item} vigila el sector {park}.',
      '+10% Speed Point yield (Speed)':
          '+10% de ganancia de Speed Points (Velocidad)',
      '+12% climb points (Elevation)': '+12% puntos de ascenso (Elevación)',
      '+15% HRV recovery rate (Recovery)':
          '+15% tasa de recuperación VFC (Recuperación)',
      'RUNNER FACTION ALLIANCE': 'ALIANZA DE FACCIONES DE CORREDORES',
      'CYBER-WOLVES': 'CIBER-LOBOS',
      'QUANTUM CHEETAHS': 'GUEPARDOS CUÁNTICOS',
      'SOLAR RAPTORS': 'RAPACES SOLARES',
      'ACTIVE GUILD SYNDICATE': 'SINDICATO DE GREMIO ACTIVO',
      'GUILD INFLUENCE TACTICAL MAP': 'MAPA TÁCTICO DE INFLUENCIA DEL GREMIO',
      'Urban parks and geolocation nodes':
          'Parques urbanos y nodos de geolocalización',
      'MY CONTROL: 48%': 'MI CONTROL: 48%',
      'Cyber-Wolves (Prague)': 'Ciber-Lobos (Praga)',
      'Solar Raptors (Brno)': 'Rapaces Solares (Brno)',
      'BIOMETRIC STRAIN TACTICAL INJECTION':
          'INYECCIÓN TÁCTICA DE CARGA BIOMÉTRICA',
      'Convert Stamina to guild influence points':
          'Convierte resistencia en puntos de influencia del gremio',
      'READY FOR DATA AIRDROP': 'LISTO PARA EL LANZAMIENTO DE DATOS',
      'UPLOADING BIOMETRICS...': 'SUBIENDO BIOMETRÍA...',
      'EXECUTE TACTICAL AIRDROP (45 STAMINA)':
          'EJECUTAR LANZAMIENTO TÁCTICO (45 RESISTENCIA)',
      'CO-OP: SYNDICATE OPERATIONS': 'COOPERATIVO: OPERACIONES DE SINDICATO',
      'ACTIVE CHALLENGES': 'DESAFÍOS ACTIVOS',
      'Operation "Mitochondrial Overload"':
          'Operación "Sobrecarga Mitocondrial"',
      'Run collective distance to charge clan antenna.':
          'Correr distancia colectiva para cargar la antena del clan.',
      'Operation "Lactate Shield"': 'Operación "Escudo de Lactato"',
      'Collective time in Zone 4+ to form defensive field.':
          'Tiempo colectivo en Zona 4+ para formar un campo defensivo.',
      'Operation "Quantum Link"': 'Operación "Enlace Cuántico"',
      'Total step count to synchronize clan aura.':
          'Número total de pasos para sincronizar el aura del clan.',
      'STEPS': 'PASOS',
      'DEPLOYABLE ARSENAL & DEFENSE': 'ARSENAL DESPLEGABLE Y DEFENSA',
      'Secure control over park {park} by deploying guild structures with GET tokens.':
          'Asegura el control sobre el parque {park} desplegando estructuras de gremio con tokens GET.',
      'Tachyon Beacon (1.5x Multiplier)':
          'Baliza de Taquiones (Multiplicador 1.5x)',
      'Quantum Shield Generator': 'Generador de Escudo Cuántico',
      'Neuro-Modulation Jammer': 'Inhibidor de Neuromodulación',
      'Tachyon Beacon': 'Baliza de Taquiones',
      'Multiplies syndicate points by 1.5x in park {park} for 24 hours.':
          'Multiplica los puntos de sindicato por 1.5x en el parque {park} durante 24 horas.',
      'Stabilizes influence in park and blocks control decay for 12 hours.':
          'Estabiliza la influencia en el parque y bloquea la degradación del control por 12 horas.',
      'Jams enemy sensors and masks our telemetry in sector.':
          'Interfiere los sensores enemigos y enmascara nuestra telemetría en el sector.',
      'Talent tree saved · rating {rating}%':
          'Árbol de talentos guardado · valoración {rating}%',
      'Unlock first: {blocked}': 'Desbloquea primero: {blocked}',
      'RANK {rank} · +{gain} {stat}': 'RANGO {rank} · +{gain} {stat}',
      'Convergence C{tier}: {title}': 'Convergencia C{tier}: {title}',
      'Need {points} more for the full path.':
          'Faltan {points} para el camino completo.',
      'Unlocked {nodes} for {points}.': '{nodes} desbloqueados por {points}.',
      'Slots are full — remove something first.':
          'Las ranuras están llenas — quita algo primero.',
      'This rank cannot be refunded now.':
          'No se puede reembolsar este rango ahora.',
      'Refunded {points} for {coins}.': '{points} reembolsados por {coins}.',
      'Build "{name}" loaded.': 'Build "{name}" cargado.',
      'No free points — win a race and come back.':
          'Sin puntos libres — gana una carrera y regresa.',
      'Nothing left to unlock in this branch.':
          'No queda nada por desbloquear en esta rama.',
      'Not enough coins': 'Monedas insuficientes',
      'Resetting talents costs {cost}. You only have {coins}.':
          'Restablecer talentos cuesta {cost}. Solo tienes {coins}.',
      'Reset talents?': '¿Restablecer talentos?',
      'Refunds all invested points and restores attributes to base level. Costs {cost}.':
          'Reembolsa todos los puntos invertidos y restaura los atributos al nivel base. Cuesta {cost}.',
      'CONFIRM': 'CONFIRMAR',
      'Talents reset · refunded {points}':
          'Talentos restablecidos · {points} reembolsados',
      'Academy Lvl {level} • {tier}': 'Academia Nvl {level} • {tier}',
      'Back to constellation': 'Volver a la constelación',
      'BIOMETRICS · {overall}': 'BIOMETRÍA · {overall}',
      'Select an ultimate talent in the tree and insert it into a slot.':
          'Selecciona un talento definitivo en el árbol e insértalo en una ranura.',
      '{title} · active ({gains})': '{title} · activo ({gains})',
      '{title} · needs {pct}% of branch ({gains})':
          '{title} · necesita {pct}% de la rama ({gains})',
      '{title} · each branch must have {pct}% ({gains})':
          '{title} · cada rama debe tener {pct}% ({gains})',
      'Unsaved Changes': 'Cambios no guardados',
      'Invested points will be lost if you leave now.':
          'Los puntos invertidos se perderán si sales ahora.',
      'LEAVE WITHOUT SAVING': 'SALIR SIN GUARDAR',
      'Name Build': 'Nombrar build',
      'Sprinter, Distance runner…': 'Velocista, Fondista…',
      'SAVE': 'GUARDAR',
      '{n} point|{n} points|{n} points': '{n} punto|{n} puntos|{n} puntos',
      '{n} coin|{n} coins|{n} coins': '{n} moneda|{n} monedas|{n} monedas',
      '{n} node|{n} nodes|{n} nodes': '{n} nodo|{n} nodos|{n} nodos',
      'Curved carbon plate with tungsten carbide micro-spikes for maximum kinetic energy return.':
          'Placa de carbono curvada con microclavos de carburo de tungsteno para el máximo retorno de energía cinética.',
      'Hydrophobic nano-fiber with sharkskin texture for radical turbulence reduction in sprints above 10 m/s.':
          'Nanofibra hidrófoba con textura de piel de tiburón para una reducción radical de turbulencias en sprints de más de 10 m/s.',
      'High-speed PPG and ECG sensor at 200 Hz for instant parasympathetic recovery detection.':
          'Sensor PPG y ECG de alta velocidad a 200 Hz para la detección instantánea de la recuperación parasimpática.',
      'Experimental fiberglass with graphene core engineered for extreme angular loads during takeoff.':
          'Fibra de vidrio experimental con núcleo de grafeno desarrollada para cargas angulares extremas en el despegue.',
      'Pneumatic compression chamber at -15 °C to accelerate blood lactate clearance by 55%.':
          'Cámara de compresión neumática a -15 °C para acelerar la eliminación de lactato en sangre en un 55%.',
      'Mobile mask with regulated oxygen fraction to accelerate ATP resynthesis after intense intervals.':
          'Máscara móvil con fracción de oxígeno regulada para acelerar la resíntesis de ATP tras intervalos intensos.',
      'Geometrically optimized Grade 5 titanium needles reducing shear friction in turns.':
          'Agujas de titanio de Grado 5 geométricamente optimizadas para reducir la fricción por cizallamiento en curvas.',
      'Heads-up display projecting split times and heart rate directly into runner field of view.':
          'Pantalla frontal que proyecta tiempos parciales y frecuencia cardíaca directamente en el campo de visión del corredor.',
      'No achievements found': 'No se encontraron logros',
      'Race and complete training sessions to unlock honors and awards.':
          'Compite y completa entrenamientos para desbloquear honores y premios.',
      'First Victory': 'Primera victoria',
      'Win your first career race.': 'Gana tu primera carrera profesional.',
      'In Form': 'En buena forma',
      'Win 5 races in total.': 'Gana 5 carreras en total.',
      'Local Hero': 'Héroe local',
      'Gain 100 fans in the community.':
          'Consigue 100 seguidores en la comunidad.',
      'Rising Star': 'Estrella en ascenso',
      'Reach 1,000 fans.': 'Alcanza los 1.000 seguidores.',
      'Getting Serious': 'Esto se pone serio',
      'Reach prestige level 5.': 'Alcanza el nivel de prestigio 5.',
      'Personal Best': 'Mejor marca personal',
      'Set a new personal best (PB).':
          'Establece una nueva mejor marca personal (PB).',
      'Athlete Stats': 'Estadísticas del atleta',
      'App Synchronization': 'Sincronización de apps',
      'CYBER-RUNNER': 'CIBER-CORREDOR',
      'CRYSTALS': 'CRISTALES',
      'DAILY STREAK: {days} DAYS': 'RACHA DIARIA: {days} DÍAS',
      'Bonus: +{bonus}% Bio-XP multiplier':
          'Bonificación: multiplicador Bio-XP +{bonus}%',
      'CYCLE SHIELD': 'ESCUDO DE CICLO',
      'Inventory: {count} pcs': 'Inventario: {count} uds.',
      'CYBERNETIC BIOMETRIC AVATAR': 'AVATAR BIOMÉTRICO CIBERNÉTICO',
      '3D visualization of runner energy aura':
          'Visualización 3D del aura energética del corredor',
      'BOOST: {seconds}s': 'IMPULSO: {seconds}s',
      'RESET CAMERA': 'REINICIAR CÁMARA',
      'DRAG TO ROTATE 3D ORBIT': 'ARRASTRA PARA ROTAR LA ÓRBITA 3D',
      'ACTIVE EFFECT: MITOCHONDRIAL REGENERATION':
          'EFECTO ACTIVO: REGENERACIÓN MITOCONDRIAL',
      'Aura exhibits standard baseline homeostasis. Brew a potion to charge shield.':
          'El aura muestra homeostasis basal estándar. Prepara una poción para cargar el escudo.',
      'DAILY BIOMETRIC RESEARCH QUESTS':
          'MISIONES DIARIAS DE INVESTIGACIÓN BIOMÉTRICA',
      'TODAY': 'HOY',
      'Mitochondrial Zone Training': 'Entrenamiento en Zona Mitocondrial',
      'Run 15 minutes in aerobic Zone 2 to stimulate mitochondrial density.':
          'Corre 15 minutos en la Zona aeróbica 2 para estimular la densidad mitocondrial.',
      'CNS Coherence Resonator': 'Resonador de Coherencia del SNC',
      'Achieve 85% cardiorespiratory stability in a 1-minute breath trainer.':
          'Consigue un 85% de estabilidad cardiorrespiratoria en el entrenador respiratorio de 1 minuto.',
      'Regeneration Potion Synthesis': 'Síntesis de Poción de Regeneración',
      'Brew an anti-inflammatory muscle recovery gel in the alchemical cauldron.':
          'Prepara un gel antiinflamatorio de recuperación muscular en el caldero alquímico.',
      'CLAIM': 'RECLAMAR',
      'DONE': 'HECHO',
      'SIMULATE EXERCISE': 'SIMULAR EJERCICIO',
      'MITOCHONDRIAL CAULDRON (POTION BREW)':
          'CALDERO MITOCONDRIAL (PREPARACIÓN DE POCIÓN)',
      'ALCHEMY': 'ALQUIMIA',
      'Brew potions by consuming herbs gathered from your active routes to trigger temporary recovery boosts.':
          'Prepara pociones consumiendo hierbas recolectadas en tus rutas activas para obtener impulsos temporales de recuperación.',
      'Herb 1 (Base):': 'Hierba 1 (Base):',
      'Herb 2 (Catalyst):': 'Hierba 2 (Catalizador):',
      'Ginger (Stamina)': 'Jengibre (Resistencia)',
      'Blueberries (Antiox)': 'Arándanos (Antioxidante)',
      'Turmeric (Shield)': 'Cúrcuma (Escudo)',
      'BREWING: {progress}%': 'PREPARANDO: {progress}%',
      'BREW POTION (REGEN BOOST)': 'PREPARAR POCIÓN (IMPULSO REGEN)',
      'ACTIVE RAID': 'INCURSIÓN ACTIVA',
      'Defeat the Weekly Boss together with your entire guild by contributing running kilometers and unlocked biometric crystals.':
          'Derrota al jefe semanal junto con todo tu gremio aportando kilómetros de carrera y cristales biométricos desbloqueados.',
      'Raid ends in: 2d 14h 22m': 'La incursión termina en: 2d 14h 22m',
      'RELEASE ENERGY (-5 crystals)': 'LIBERAR ENERGÍA (-5 cristales)',
      'TOP GUILD CONTRIBUTORS (KILOMETERS & RESONANCE):':
          'PRINCIPALES CONTRIBUYENTES DEL GREMIO (KILÓMETROS Y RESONANCIA):',
      'You (NeonStrider)': 'Tú (NeonStrider)',
      '✨ Quest "{title}" completed! You earned +{xp} Bio-XP and +{crystals} Cyber-Crystals!':
          '✨ ¡Misión "{title}" completada! ¡Ganaste +{xp} Bio-XP y +{crystals} Ciber-Cristales!',
      '👑 LEVEL UP! Your Academy Level increased! Unlocked new talents.':
          '👑 ¡SUBIDA DE NIVEL! ¡Tu nivel de academia aumentó! Nuevos talentos desbloqueados.',
      '🛡️ Streak Shield ACTIVATED! Your {days}-day streak is protected for 24 hours.':
          '🛡️ ¡Escudo de Racha ACTIVADO! Tu racha de {days} días está protegida durante 24 horas.',
      '🧪 Potion Brewed: {name}! (+15% Stamina Recovery active)':
          '🧪 ¡Poción preparada: {name}! (+15% de recuperación de resistencia activa)',
      '❌ Insufficient Cyber-Crystals to release clan energy.':
          '❌ Cristales cibernéticos insuficientes para liberar energía del clan.',
      'Clan Endurance Potion ({ing1} + {ing2})':
          'Poción de resistencia del clan ({ing1} + {ing2})',
      'Campus Stadium': 'Estadio del campus',
      'Upgrade Laboratory': 'Laboratorio de mejoras',
      'Records Museum': 'Museo de récords',
      'Recover Clinic': 'Clínica de recuperación',
      'Diet Kitchen': 'Cocina dietética',
      'Wind Tunnel': 'Túnel de viento',
      'Altitude Vault': 'Cámara de altitud',
      'Focus Temple': 'Templo de concentración',
      'Guild Hall': 'Sala del gremio',
      'Open Boutique': 'Abrir boutique',
      'Hall of Records': 'Salón de la fama y récords',
      'Cadence Tunnel': 'Túnel de cadencia',
      'Cyber Nexus': 'Nexo cibernético',
      'Guild Fortress': 'Fortaleza del gremio',
      'Event: {event}': 'Prueba: {event}',
      'Strategy: {strat}': 'Estrategia: {strat}',
      'Atmosphere: {atm}': 'Atmósfera: {atm}',
      'Form: {form}%': 'Forma: {form}%',
      'Wins: {n}': 'Victorias: {n}',
      'Podiums: {n}': 'Podios: {n}',
      'Launch the race simulator directly from the safe hub.':
          'Inicia el simulador de carrera directamente desde el campus seguro.',
      'Review recovery, mechanics and progression in a stable text-first mode.':
          'Revisa la recuperación, la mecánica y la progresión en un modo estable.',
      'Browse style, identity and gear concepts without the heavy renderer.':
          'Explora estilo, identidad y equipamiento prémium sin el renderizador pesado.',
      'Read legacy, achievements and season progress in safe mode.':
          'Consulta el salón de la fama, los logros y el progreso de temporada en modo seguro.',
      'Relax and release muscle tension with the breath-sync mini-game.':
          'Relaja la tensión muscular y recupérate con el minijuego de sincronización respiratoria.',
      'Customize fueling plans and analyze glycemic curve trends.':
          'Personaliza los planes de nutrición y analiza las tendencias de la curva glucémica.',
      'Run cadence-assist intervals in the visual rhythm simulator.':
          'Corre intervalos de cadencia en el simulador de ritmo visual.',
      'Train VO2 max aerobic base and trigger hematocrit stimulus.':
          'Entrena la base aeróbica de VO2 máx y activa el estímulo del hematocrito.',
      'Calibrate deep focus with custom binaural ambient soundscapes.':
          'Calibra la concentración profunda y la meditación en el nexo cibernético.',
      'Coordinate club wars, co-op raids, and share Kudos with friends.':
          'Coordina guerras de clubes, incursiones cooperativas y comparte Kudos con amigos.',
      'Rivals': 'Rivales',
      'Combined Events': 'Pruebas combinadas',
      'Decathlon': 'Decatlón',
      'Heptathlon': 'Heptatlón',
      'Start Combined Event': 'Iniciar prueba combinada',
      'Standings': 'Clasificaciones',
      'Diamond League': 'Liga de Diamante',
      'Meets': 'Reuniones',
      'Simulate Meet': 'Simular reunión',
      'Prize Purse': 'Bolsa de premios',
      'Diamond Trophy': 'Trofeo de Diamante',
      'Points Table': 'Tabla de puntos',
      'Next Meet': 'Próxima reunión',
      'Simulate Race': 'Simular carrera',
      'Diamond League Champion': 'Campeón de la Diamond League',
      'Congratulations! You won the Diamond Trophy.':
          '¡Felicidades! Has ganado el Trofeo de Diamante.',
      'Finish: {place} ({pts} pts, {prize})':
          'Meta: {place} ({pts} pts, {prize})',
      'Qualified': 'Clasificado',
      'Not Qualified': 'No clasificado',
      'Hra': 'Juego',
      'Active': 'Activo',
      'Manage': 'Gestionar',
      'Activate': 'Activar',
      'Restore': 'Restaurar',
      'Free Tier': 'Plan gratuito',
      'About': 'Acerca de la app',
      'Personal Bests': 'Marcas personales',
      'Equipment & Shoes': 'Equipamiento y zapatillas',
      'Settings & Integrations': 'Ajustes e integraciones',
      'Recovery & Rest Center': 'Centro de recuperación y descanso',
      'Training Planner & Blocks': 'Planificador de entrenamiento y bloques',
      'Scientific Lab & Diagnostics': 'Laboratorio científico y diagnóstico',
      'Command Deck (50+ modules & OS)': 'Command Deck (50+ módulos y OS)',
      'Sensors & Data Telemetry': 'Sensores y telemetría de datos',
      'Connected Services (Strava, Garmin)':
          'Servicios conectados (Strava, Garmin)',
      'Preferences & App Settings': 'Preferencias y ajustes de la app',
      'Fitness & Recovery': 'Forma física y recuperación',
      'Readiness': 'Preparación',
      'Optimal': 'Óptimo',
      'Workouts': 'Entrenamientos',
      'Recorded': 'Registrados',
      'Active Shoes': 'Zapatillas activas',
      'Tracked': 'Rastreadas',
      'Resting HR': 'FC en reposo',
      'Baseline': 'Línea base',
      'LANGUAGE & REGION': 'IDIOMA Y REGIÓN',
      'SUBSCRIPTION & VIP MEMBERSHIP': 'SUSCRIPCIÓN Y MEMBRESÍA VIP',
      'APPLICATION & NETWORK MODE': 'MODO DE APLICACIÓN Y RED',
      'GRAPHICS & HAPTICS (PERFORMANCE)': 'GRÁFICOS Y HÁPTICA (RENDIMIENTO)',
      'AI COACH (COACH ENGINE)': 'ENTRENADOR IA (COACH ENGINE)',
      'CONNECTED FITNESS SERVICES': 'SERVICIOS DE FITNESS CONECTADOS',
      'CLOUD BACKUP & ACCOUNT': 'COPIA EN LA NUBE Y CUENTA',
      'GUIDE & COMPLIANCE': 'GUÍA Y CUMPLIMIENTO',
      'Language change applies immediately across the app and training plan.':
          'El cambio de idioma se aplica inmediatamente en toda la app y el plan de entrenamiento.',
      'You can change or cancel your subscription anytime in your Apple ID settings.':
          'Puedes cambiar o cancelar tu suscripción en cualquier momento en los ajustes de tu Apple ID.',
      'You can change or cancel your subscription anytime in your Google Play account settings.':
          'Puedes cambiar o cancelar tu suscripción en cualquier momento en los ajustes de tu cuenta de Google Play.',
      'You can change or cancel your subscription anytime in your Apple ID / Google account settings.':
          'Puedes cambiar o cancelar tu suscripción en cualquier momento en los ajustes de tu cuenta Apple ID / Google.',
      'Subscription unlocks full biomechanics, 3D stadium, and unlimited AI coach.':
          'La suscripción desbloquea biomecánica completa, estadio 3D y entrenador IA ilimitado.',
      'Full Offline Mode': 'Modo sin conexión completo',
      'Cloud & Online Mode': 'Modo nube y en línea',
      'Development Online Mode': 'Modo de desarrollo en línea',
      'Stand-alone mobile operation without cloud':
          'Funcionamiento móvil independiente sin nube',
      'Online cloud sync enabled': 'Sincronización en la nube activada',
      'Connected to PC server (localhost)':
          'Conectado al servidor del PC (localhost)',
      'Everything runs 100% locally on device. 26 disciplines, biometrics, AI coach, and 3D stadium work without internet.':
          'Todo se ejecuta 100 % en local en el dispositivo. 26 disciplinas, biometría, entrenador IA y estadio 3D funcionan sin internet.',
      'Synchronizes your workouts, recovery, and backups securely with cloud services.':
          'Sincroniza tus entrenamientos, recuperación y copias de seguridad de forma segura con la nube.',
      'App connects to local development server on PC.':
          'La aplicación se conecta al servidor local de desarrollo en el PC.',
      'Graphics profile and haptics adapt to battery state and CPU temperature.':
          'El perfil gráfico y la háptica se adaptan al nivel de batería y temperatura de la CPU.',
      '3D Stadium graphics profile': 'Perfil gráfico del estadio 3D',
      'Phone haptic feedback': 'Respuesta háptica del teléfono',
      'Tactile feedback on start, foot strike, and breaking records':
          'Respuesta táctil en la salida, pisada y nuevos récords',
      'Test haptics': 'Probar háptica',
      '3D spatial background effects': 'Efectos espaciales 3D de fondo',
      'Enable stadium spatial mesh and particle effects':
          'Activar malla espacial del estadio y efectos de partículas',
      'Olympic Stadium Guide': 'Guía del estadio olímpico',
      'World Athletics rules, running cadence, and technique':
          'Reglas de World Athletics, cadencia de carrera y técnica',
      'Health protection policy & WADA ISPP compliance':
          'Política de protección de la salud y cumplimiento WADA ISPP',
      '100% local storage, zero tracking, and biometric protection':
          'Almacenamiento 100 % local, cero rastreo y protección biométrica',
      '100 lifestyle, biomechanics, and terrain variables power AI recommendations.':
          '100 variables de estilo de vida, biomecánica y terreno impulsan las recomendaciones de IA.',
      'Lifestyle, recovery, and terrain configuration':
          'Configuración de estilo de vida, recuperación y terreno',
      'Configure': 'Configurar',
      'Data is encrypted and securely backed up in the cloud.':
          'Los datos están cifrados y respaldados de forma segura en la nube.',
      'Sign in to sync and restore data after reinstalling.':
          'Inicia sesión para sincronizar y restaurar datos tras reinstalar.',
      'Cloud backup active': 'Copia en la nube activa',
      'Sign in to sync data': 'Inicia sesión para sincronizar datos',
      'Download workouts and stats from cloud':
          'Descargar entrenamientos y estadísticas de la nube',
      'Workouts from Garmin watches and Strava automatically sync to your athletic profile.':
          'Los entrenamientos de relojes Garmin y Strava se sincronizan automáticamente con tu perfil atlético.',
      'Automatic run sync': 'Sincronización automática de carreras',
      'Activities, heart rate, and sleep':
          'Actividades, frecuencia cardíaca y sueño',
      'App version': 'Versión de la app',
      'Privacy & Data (GDPR)': 'Privacidad y datos (RGPD)',
      'Connect Strava': 'Conectar Strava',
      'Choose a connection method to sync your training activities.':
          'Elige un método de conexión para sincronizar tus entrenamientos.',
      'Official Strava browser authorization':
          'Autorización oficial de Strava en el navegador',
      'Test connection (Sandbox)': 'Conexión de prueba (Sandbox)',
      'Connection simulation failed.': 'Error al simular la conexión.',
      'Garmin Connect Authorization': 'Autorización de Garmin Connect',
      '1. Click "Authorize" in the opened Garmin window.':
          '1. Haz clic en "Authorize" en la ventana abierta de Garmin.',
      '2. Wait for redirect back to the app.':
          '2. Espera la redirección de vuelta a la aplicación.',
      '3. Connection will complete automatically.':
          '3. La conexión se completará automáticamente.',
      'Simulate connection (Sandbox)': 'Simular conexión (Sandbox)',
      'Disconnect Garmin Connect?': '¿Desconectar Garmin Connect?',
      'This will stop automatic activity and wellness data sync from Garmin. Your existing data will remain.':
          'Esto detendrá la sincronización automática de actividades y datos de bienestar desde Garmin. Tus datos existentes se conservarán.',
      'Disconnect Garmin': 'Desconectar Garmin',
      'Failed to connect to Garmin Connect.':
          'Error al conectar con Garmin Connect.',
      'Purchases restored successfully!': '¡Compras restauradas con éxito!',
      'No previous purchases found.': 'No se encontraron compras anteriores.',
      'Manage subscription in store': 'Gestionar suscripción en la tienda',
      'Restore previous purchases': 'Restaurar compras anteriores',
      'Unlock full potential with premium membership':
          'Desbloquea todo el potencial con la membresía premium',
      'No ads and double XP boost': 'Sin anuncios y doble impulso de XP',
      'Advanced metrics, satellite maps, and 100% ad-free':
          'Métricas avanzadas, mapas satelitales y 100 % sin anuncios',
      'Bioenergetics, lactate curves, and 100% ad-free':
          'Bioenergética, curvas de lactato y 100 % sin anuncios',
      'Telemetry & Data Unlock': 'Telemetría y desbloqueo de datos',
      'History is loading...': 'Cargando historial...',
      'Equipment stats are loading...':
          'Cargando estadísticas de equipamiento...',
      'pairs': 'pares',
      'Sign in to restore data after reinstalling the app':
          'Inicia sesión para restaurar tus datos tras reinstalar la app',
      'Add the AWS credentials to enable sign-in':
          'Agrega las credenciales de AWS para habilitar el inicio de sesión',
      'Not set': 'No configurado',
      'AWS user ID: ': 'ID de usuario AWS: ',
      'Backup Diagnostics': 'Diagnóstico de copias',
      'Refreshing...': 'Actualizando...',
      'Refresh diagnostics': 'Actualizar diagnóstico',
      'Disconnected from Strava': 'Desconectado de Strava',
      'Failed to connect to Strava': 'Error al conectar con Strava',
      'Sync your activities automatically':
          'Sincroniza tus actividades automáticamente',
      'Coach plánuje celý týden, ale po dokončených a odreviewovaných session umí přestavět i další dny.':
          'El entrenador planifica toda la semana y puede reajustar los próximos días tras revisar cada sesión.',
      'Běh': 'Carrera',
      'Kolo': 'Ciclismo',
      'Cyklo detail': 'Detalle ciclista',
      'Cyklostezky': 'Carriles bici',
      'Export overlaye se nepovedl: \$e':
          'Error al exportar la superposición: \$e',
      'Export souhrnu, trasy a splitů do PNG.':
          'Exportar resumen, ruta y parciales a PNG.',
      'Otevřít overlaye': 'Abrir superposiciones',
      'Počet sloupců': 'Número de columnas',
      'Počítám hexy': 'Calculando hexágonos',
      'Sdílení overlaye bylo zrušeno.':
          'Se canceló la compartición de la superposición.',
      'Sdílení overlaye se nepovedlo: \$e':
          'Error al compartir la superposición: \$e',
      'Sdílet': 'Compartir',
      'Sledovat mě': 'Seguirme',
      'Statistiky mapy': 'Estadísticas del mapa',
      'Stáhnout overlaye': 'Descargar superposiciones',
      'Světlý text': 'Texto claro',
      'Sync do kalendáře': 'Sincronizar al calendario',
      'Turistické': 'Senderismo',
      'Uložit PNG': 'Guardar PNG',
      'Velikost písma': 'Tamaño de fuente',
      'Vše': 'Todo',
      'Privacy Policy': 'Política de privacidad',
      'Terms of Service': 'Términos de servicio',
      'Strava Authorization': 'Autorización de Strava',
      '1. Click "Authorize" in the Strava page that opened':
          '1. Haz clic en "Authorize" en la página de Strava abierta',
      '2. Wait for redirect back to app': '2. Espera la redirección a la app',
      '3. Connection will complete automatically':
          '3. La conexión se completará automáticamente',
      'OK': 'OK',
      'Disconnect Strava?': '¿Desconectar Strava?',
      'This will stop syncing activities from Strava. Your existing synced activities will remain in the app.':
          'Esto detendrá la sincronización de actividades desde Strava. Tus actividades ya sincronizadas permanecerán en la app.',
      'Complete sign-in in the opened Google window.':
          'Completa el inicio de sesión en la ventana de Google abierta.',
      'Sign out of Google account?': '¿Cerrar sesión de Google?',
      'This will disconnect the Google account and cloud restore will not be available until you sign in again.':
          'Esto desconectará tu cuenta de Google y la restauración en la nube no estará disponible hasta que vuelvas a iniciar sesión.',
      'Google account disconnected.': 'Cuenta de Google desconectada.',
      'Could not launch URL': 'No se pudo abrir la URL',
      'Strava': 'Strava',
      'Open Privacy Policy': 'Abrir política de privacidad',
      'Failed to load profile': 'No se pudo cargar el perfil',
      'Today Brief': 'Resumen de hoy',
      'CONFIDENCE: ': 'CONFIANZA: ',
      'FRESHNESS: ': 'FRESCURA: ',
      'LIVE': 'EN VIVO',
      'Not closed yet': 'Aún sin cerrar',
      'session done': 'sesión completada',
      'sessions done': 'sesiones completadas',
      'Failed to establish database connection with Runcyra backend.':
          'No se pudo establecer conexión con la base de datos del backend de Runcyra.',
      'No active training priorities':
          'Sin prioridades de entrenamiento activas',
      'Priorities will appear here once the coach schedules activities.':
          'Las prioridades aparecerán aquí cuando el entrenador programe actividades.',
      'WHAT NOW?': '¿Y AHORA QUÉ?',
      'Fuel': 'Nutrición',
      'Recovery': 'Recuperación',
      'Simulated Voice': 'Voz simulada',
      'CRITICAL': 'CRÍTICO',
      'WARNING': 'ADVERTENCIA',
      'Critical wear: Cushioning integrity is at \$percentage%. Consider replacing this shoe.':
          'Desgaste crítico: la amortiguación está al \$percentage%. Considera cambiar esta zapatilla.',
      'Shoe exceeded 500 km: \$distance km. Cushioning integrity is \$percentage%.':
          'Zapatilla superó 500 km: \$distance km. Amortiguación al \$percentage%.',
      'Low cushioning: Integrity is at \$percentage%. We recommend adding a new pair to rotation.':
          'Amortiguación baja: integridad al \$percentage%. Recomendamos sumar otro par a tu rotación.',
      '4x100m Relay Race': 'Relevo 4x100m',
      'Start Relay Race': 'Iniciar carrera de relevos',
      'Submit Baton Pass': 'Entregar testigo',
      'Tap in the zone!': '¡Toca en la zona!',
      'Perfect Exchange!': '¡Entrega perfecta!',
      'Good Exchange': 'Buena entrega',
      'Poor Exchange': 'Entrega floja',
      'Baton Dropped!': '¡Testigo caído!',
      'Disqualified!': '¡Descalificado!',
      'Place': 'Puesto',
      'Time Saved': 'Tiempo ahorrado',
      'Dismiss': 'Cerrar',
      'Rival Teams': 'Equipos rivales',
      'Leg': 'Posta',
      'Exchanges': 'Entregas',
      'Baton pass minigame': 'Minijuego de entrega del testigo',
      'Rewards': 'Recompensas',
      'Current Event': 'Prueba actual',
      'Total Score': 'Puntuación total',
      'Projected Score': 'Puntuación proyectada',
      'Foul!': '¡Nulo!',
      'Perfect Attempt!': '¡Intento perfecto!',
      'Good Attempt': 'Buen intento',
      'Poor Attempt': 'Intento discreto',
      'Minigame Active': 'Minijuego activo',
      'Submit Attempt': 'Enviar intento',
      'Submit Performance': 'Enviar marca',
      'Training Zone Calibration': 'Calibración de zonas de entrenamiento',
      'Training Zone Calibration Center':
          'Centro de calibración de zonas de entrenamiento',
      'Auto-Adapt to Training Data': 'Auto-adaptar según entrenamientos',
      'If enabled, zones are automatically updated based on your peak heart rate and paces from workouts.':
          'Si está activado, las zonas se actualizan automáticamente según tu frecuencia cardíaca máxima y ritmos reales.',
      'Manual Test Calculators': 'Calculadoras de tests manuales',
      'History Estimator': 'Estimador histórico',
      'Calculate Zones': 'Calcular zonas',
      'Save & Apply': 'Guardar y aplicar',
      'Cooper 12-Min Test': 'Test de Cooper de 12 min',
      'Karvonen HRR': 'Karvonen (HRR)',
      'LTHR (Joe Friel)': 'LTHR (Joe Friel)',
      'FTP (Power)': 'FTP (Potencia)',
      'Threshold Parameter': 'Parámetro umbral',
      'Enter the test result value below to calibrate your zones.':
          'Introduce el resultado del test para calibrar tus zonas.',
      'Current Zones': 'Zonas actuales',
      'Calculated Zones': 'Zonas calculadas',
      'Estimated from past 30 days': 'Estimado de los últimos 30 días',
      'Recalibrate Now': 'Recalibrar ahora',
      'Auto-Adaptive: Active': 'Autoadaptación: Activa',
      'Edit heart rate parameters': 'Editar parámetros de frecuencia cardíaca',
      'Resting HR (bpm)': 'FC en reposo (bpm)',
      'Edit Heart Rate Settings': 'Editar ajustes de frecuencia cardíaca',
      'Invalid values entered. Please check that Max HR and Resting HR are in standard ranges.':
          'Valores no válidos. Revisa que la FC máxima y en reposo estén en rangos normales.',
      'Card Theme': 'Tema de la tarjeta',
      'Classic': 'Clásico',
      'Cyberpunk': 'Cyberpunk',
      'Dark Neon': 'Neón oscuro',
      'Minimalist': 'Minimalista',
      'Shoe rotation stats': 'Estadísticas de rotación de zapatillas',
      'Locker Rotation': 'Rotación del vestuario',
      'Each preset is a previewable surface logic, not just a style tile. The value is in what signal gets promoted onto limited space.':
          'Cada preajuste es una lógica de superficie previsualizable, no solo un estilo. El valor está en qué señal se prioriza en espacio limitado.',
      'Runner': 'Corredor',
      'Durable engine': 'Motor resistente',
      'Build consistency': 'Construir constancia',
      'FREE TIER': 'PLAN GRATUITO',
      'Biometrics & workout sync': 'Biometría y sincronización',
      'Steps, Sleep, HRV & Workouts': 'Pasos, sueño, HRV y sesiones',
      'Workouts from Apple Health, Garmin, and Strava automatically sync to your athletic profile.':
          'Los entrenamientos de Apple Health, Garmin y Strava se sincronizan automáticamente con tu perfil atlético.',
      'Write workouts to Apple Health':
          'Guardar entrenamientos en Apple Health',
      'Write workouts to Health Connect':
          'Guardar entrenamientos en Health Connect',
      'Automatically save finished GPS runs to Health':
          'Guarda automáticamente las carreras GPS completadas en Salud',
      'Share Performance Card': 'Compartir tarjeta de rendimiento',
      'Send to Watch': 'Enviar al Watch',
      'Plan tomorrow': 'Planificar mañana',
      'Close fuel gap': 'Cerrar déficit energético',
      'Back this session with recovery fuel and hydration.':
          'Respalda esta sesión con comida de recuperación e hidratación.',
      'Keep the next session supported with cleaner fuel timing.':
          'Acompaña la próxima sesión con mejor horario de nutrición.',
      'Protect recovery': 'Proteger recuperación',
      'Tune the notes': 'Completar notas',
      'Longer load means tomorrow should stay supportive.':
          'Mayor carga significa que mañana conviene mantener intensidad suave.',
      'Capture the session context while it is still fresh.':
          'Registra tus sensaciones de la sesión mientras estén frescas.',
      'Check whether discipline, protein or recovery is the next repeatable edge.':
          'Comprueba si la disciplina, la proteína o la recuperación es tu próxima ventaja.',
      'Reachable & synced': 'Disponible y sincronizado',
      'Paired, app installed': 'Emparejado, app instalada',
      'Paired, install Watch app': 'Emparejado — instala la app en el Watch',
      'Not paired': 'No emparejado',
      'Sync': 'Sincronizar',
      'Watch workout saved': 'Entrenamiento del Apple Watch guardado',
      'Apple Watch synced': 'Apple Watch sincronizado',
      'APPLE METRICKIT DIAGNOSTICS': 'DIAGNÓSTICO APPLE METRICKIT',
      'Clear Outbox': 'Vaciar cola',
      'MetricKit outbox cleared': 'Cola de MetricKit vaciada',
      'Cloud endpoint not configured': 'Servidor en la nube no configurado',
      'Local development backend active': 'Backend local de desarrollo activo',
      'MONDAY': 'LUNES',
      'TUESDAY': 'MARTES',
      'WEDNESDAY': 'MIÉRCOLES',
      'THURSDAY': 'JUEVES',
      'FRIDAY': 'VIERNES',
      'SATURDAY': 'SÁBADO',
      'SUNDAY': 'DOMINGO',
      'JANUARY': 'ENERO',
      'FEBRUARY': 'FEBRERO',
      'MARCH': 'MARZO',
      'APRIL': 'ABRIL',
      'MAY': 'MAYO',
      'JUNE': 'JUNIO',
      'JULY': 'JULIO',
      'AUGUST': 'AGOSTO',
      'SEPTEMBER': 'SEPTIEMBRE',
      'OCTOBER': 'OCTUBRE',
      'NOVEMBER': 'NOVIEMBRE',
      'DECEMBER': 'DICIEMBRE',
      'Mon': 'Lun',
      'Tue': 'Mar',
      'Wed': 'Mié',
      'Thu': 'Jue',
      'Fri': 'Vie',
      'Sat': 'Sáb',
      'Sun': 'Dom',
      'Monday': 'Lunes',
      'Tuesday': 'Martes',
      'Wednesday': 'Miércoles',
      'Thursday': 'Jueves',
      'Friday': 'Viernes',
      'Saturday': 'Sábado',
      'Sunday': 'Domingo',
      'Good morning': 'Buenos días',
      'Good afternoon': 'Buenas tardes',
      'Good evening': 'Buenas noches',
      'Predictor': 'Predictor',
      'Shoes': 'Zapatillas',
      'Smartwatch': 'Reloj',
      'DAILY STRAIN & RECOVERY': 'ESFUERZO Y RECUPERACIÓN DIARIA',
      'WAITING FOR SENSOR DATA': 'ESPERANDO DATOS DEL SENSOR',
      'Connect Apple Health or a smartwatch for real recovery and strain scores.':
          'Conecta Apple Health o un reloj inteligente para obtener puntuaciones reales.',
      'READY TO PERFORM': 'LISTO PARA RENDIR',
      'MAINTENANCE MODE': 'MODO MANTENIMIENTO',
      'RECOVERY NEEDED': 'NECESITA RECUPERACIÓN',
      'Target strain: {min} - {max}': 'Esfuerzo objetivo: {min} – {max}',
      'baseline {value}': 'base {value}',
      'Sleep': 'Sueño',
      'debt +{min}m': 'déficit +{min}m',
      'recovered': 'recuperado',
      'Recovery jog Z1 (Smart Coach)': 'Trote regenerativo Z1 (Smart Coach)',
      'Adapted from morning biometrics and muscle fatigue to restore parasympathetic recovery and clear lactate.':
          'Adaptado según la biometría matutina y la fatiga muscular para recuperar.',
      'Today adapted for recovery': 'Hoy adaptado para recuperación',
      'Plan adjusted to an easy Z1 recovery jog.':
          'Plan ajustado a un trote suave Z1.',
      'Electrolyte hydration and light recovery nutrition.':
          'Hidratación con electrolitos y nutrición ligera.',
      "Today's workout saved as an easy recovery jog. Fuel: {hint}":
          'Entreno de hoy guardado como trote suave. Energía: {hint}',
      "Today's workout saved as an easy recovery jog.":
          'Entreno de hoy guardado como trote regenerativo suave.',
      'Morning coach adaptation: Low recovery / fatigue detected':
          'Adaptación matutina: baja recuperación o fatiga detectada',
      'Recovery shield activated! Your streak is protected today.':
          '¡Escudo de recuperación activado! Tu racha está protegida hoy.',
      'Shield was already activated today or has been used.':
          'El escudo ya fue activado hoy o está agotado.',
      'Pre-run setup': 'Preparación previa',
      'Choose footwear, pace, and options':
          'Elige zapatillas, ritmo y opciones',
      'GPS ready': 'GPS listo',
      'DEFAULT RUNNING SHOES': 'ZAPATILLAS PREDETERMINADAS',
      'Change shoes': 'Cambiar zapatillas',
      'Standard training shoes': 'Zapatillas de entrenamiento estándar',
      'Logged {dist} km / max {max} km':
          'Registrados {dist} km / máx. {max} km',
      'Ready to record': 'Listo para grabar',
      'WORKOUT TYPE': 'TIPO DE ENTRENO',
      'Free run': 'Carrera libre',
      'Pacer pace': 'Ritmo Pacer',
      'Intervals': 'Intervalos',
      'CADENCE METRONOME (SPM)': 'METRÓNOMO DE CADENCIA (SPM)',
      'OFF': 'APAGADO',
      '{spm} SPM': '{spm} PPM',
      'Off': 'Apagado',
      'RUN NOW': 'CORRER AHORA',
      'Audio Coach & Pacing': 'Entrenador de Audio y Ritmo',
      'Voice pace cues and cadence metronome':
          'Indicaciones de ritmo por voz y metrónomo',
      'Smart Audio Ducking': 'Atenuación Inteligente',
      'Music automatically lowers to 20% during split and pace alerts.':
          'La música baja al 20 % automáticamente durante los avisos de ritmo.',
      'STEP CADENCE METRONOME (SPM)': 'METRÓNOMO DE CADENCIA (PPM)',
      'Sample cue: Pace four fifty-five per kilometer, staying in zone two.':
          'Prueba de voz: Ritmo cuatro cincuenta y cinco por kilómetro, zona dos.',
      'Speaking...': 'Hablando...',
      'Test voice cue (TTS)': 'Probar aviso de voz (TTS)',
      'Pacer & split calculator': 'Pacer y calculadora de parciales',
      'Convert splits and target race times':
          'Conversión de parciales y tiempos objetivo',
      'Audio coach': 'Entrenador de audio',
      'Voice pace and heart-rate zone alerts':
          'Avisos de voz de ritmo y zonas cardíacas',
      'Route planner': 'Planificador de rutas',
      "Maps and loops for today's run": 'Mapas y circuitos para hoy',
      'RUNNING TOOLS': 'HERRAMIENTAS DE CARRERA',
      'More metrics & activity': 'Más métricas y actividad',
      'Pro Lab & Tools': 'Pro Lab y Herramientas',
      'Deep performance labs, biofeedback & command deck':
          'Laboratorios avanzados, biofeedback y centro de mando',
      'More metrics & recent activity': 'Más métricas y actividad reciente',
      'Load • Predictor • Shoes • Smartwatch':
          'Carga • Predictor • Zapatillas • Reloj',
      'Adjust today': 'Ajustar hoy',
      'Fuel: {hint}': 'Energía: {hint}',
      "On today's schedule": 'En el plan de hoy',
      'DISTANCE': 'DISTANCIA',
      'TARGET PACE': 'RITMO OBJETIVO',
      'EST. TIME': 'TIEMPO EST.',
      'ALERT: ELEVATED NIGHTTIME RESPIRATION':
          'ALERTA: RESPIRACIÓN NOCTURNA ELEVADA',
      'COACH ADAPTATION: LOW RECOVERY ({score}%)':
          'ADAPTACIÓN DEL COACH: BAJA RECUPERACIÓN ({score}%)',
      'Overnight respiratory rate suggests possible illness. Hard training is not recommended.':
          'La frecuencia respiratoria nocturna sugiere posible infección. No se recomienda entreno intenso.',
      'Your autonomic nervous system shows high fatigue. We recommend an easy recovery jog or activating your Rest Shield today.':
          'Tu sistema nervioso muestra fatiga alta. Recomendamos un trote suave o activar el escudo de descanso.',
      'Switch to Z1 jog': 'Cambiar a trote Z1',
      'Activate rest shield': 'Activar escudo',
      'Start workout': 'Iniciar entreno',
      'RECOVERY SHIELD': 'ESCUDO DE RECUPERACIÓN',
      'SUPERCOMPENSATION': 'SUPERCOMPENSACIÓN',
      'Your body is supercompensating fatigue and building mitochondria today.':
          'Tu cuerpo está supercompensando la fatiga y creando mitocondrias hoy.',
      'Recovery Shield active. Muscle fibers and cellular enzymes are adapting recent training load into higher fitness today. Take full rest or opt for an easy shakeout jog by feel.':
          'Escudo activo. Las fibras musculares se adaptan a la carga. Descansa por completo o haz un trote muy suave.',
      'Recovery & Sleep': 'Recuperación y Sueño',
      'Quality protein, hydration, and deep sleep for anabolic restoration.':
          'Proteína de calidad, hidratación y sueño profundo para reparar tejidos.',
      'Easy recovery shakeout': 'Trote suave regenerativo',
      'Zone 1 (below 65% HRmax) to flush metabolites and stimulate blood flow.':
          'Zona 1 (< 65 % FCmáx) para limpiar metabolitos y activar la circulación.',
      'Start free run': 'Iniciar carrera libre',
      'Training Plan': 'Plan de Entrenamiento',
      'WEEKLY VOLUME': 'VOLUMEN SEMANAL',
      '0 RUNS': '0 CARRERAS',
      'No run logged today yet. Recovery in progress.':
          'Aún no hay carrera hoy. Recuperación en curso.',
      'No workout recorded on this day.':
          'No se registró ningún entreno en este día.',
      'Go run': 'Salir a correr',
      'Weekly goal': 'Objetivo semanal',
      'Weekly distance goal': 'Objetivo semanal de distancia',
      'RECENT ACTIVITY': 'ACTIVIDAD RECIENTE',
      'Fully recovered • Ready for load':
          'Totalmente recuperado • Listo para carga',
      'Post-run recovery: {hours}h remaining':
          'Recuperación tras carrera: quedan {hours} h',
      'FIRST RUN': 'PRIMERA CARRERA',
      'Ready': 'Listo',
      'Head out for your first run': 'Sal a tu primera carrera',
      'Track your route, pace, and heart rate with Runcyra GPS or import past activities from Strava, Garmin, or GPX files.':
          'Registra ruta, ritmo y pulso con Runcyra GPS o importa actividades de Strava, Garmin o archivos GPX.',
      'Start GPS run': 'Iniciar carrera GPS',
      'Log workout manually': 'Registrar entreno manual',
      'Start Run': 'Iniciar carrera',
      'Tools': 'Herramientas',
      'Ad-free experience': 'Experiencia sin anuncios',
      'Removes all AdMob banners, interstitials, and sponsored video placements.':
          'Elimina todos los banners de AdMob, intersticiales y vídeos patrocinados.',
      'Double Sync & XP Boost': 'Double Sync y XP Boost',
      'Double recovery speed and Energy Coins from calories burned in real training.':
          'Doble velocidad de recuperación y Energy Coins por calorías quemadas.',
      'Weather & Unlimited Logging': 'Clima y registro ilimitado',
      'Live meteorological insights for every workout without daily limits.':
          'Datos meteorológicos en vivo para cada sesión sin límites diarios.',
      'Advanced training metrics': 'Métricas avanzadas de entreno',
      'Pace zones, VO2max estimates, recovery readiness, and detailed load analysis.':
          'Zonas de ritmo, VO2max, disposición y análisis detallado de carga.',
      'Satellite & terrain maps': 'Mapas satelitales y de terreno',
      'Satellite imagery, topographic layers, and a personal heatmap of all your runs.':
          'Imágenes satelitales, capas topográficas y mapa de calor personal.',
      'Widget Studio Pro': 'Widget Studio Pro',
      'Create and export high-resolution 9:16 run infographics for social sharing.':
          'Crea y exporta infografías 9:16 de alta resolución de tus carreras.',
      'All PLUS benefits included': 'Todas las ventajas PLUS incluidas',
      'Zero ads, XP boost, and unlimited workout logging without restrictions.':
          'Cero anuncios, impulso XP y registro ilimitado sin restricciones.',
      'All PRO & PLUS benefits included': 'Todas las ventajas PRO y PLUS',
      'Complete ad-free experience, satellite maps, Widget Studio, and XP boosters.':
          'Experiencia sin anuncios, mapas satelitales, Widget Studio y XP.',
      'Bioenergetics & Lactate Models': 'Bioenergética y Modelos de Lactato',
      'Peronnet-Thibault metabolic curves, anaerobic capacity, and race predictions.':
          'Curvas metabólicas Peronnet-Thibault, capacidad anaeróbica y predicciones.',
      'VIP Olympic Gold Status': 'Estado VIP Oro Olímpico',
      'Gold leaderboard styling and an exclusive champion badge on your profile.':
          'Nombre dorado en clasificaciones e insignia exclusiva de campeón.',
      'Monthly Diamonds & Coins Grant': 'Diamantes y monedas mensuales',
      '500 diamonds + 50,000 Energy Coins every month to unlock premium gear.':
          '500 diamantes + 50 000 Energy Coins cada mes para equipo premium.',
      'Purchase failed or was cancelled. Please try again.':
          'La compra falló o fue cancelada. Inténtalo de nuevo.',
      'Purchase was cancelled.': 'La compra fue cancelada.',
      'Disable Offline Mode to verify your account before subscribing.':
          'Desactiva el modo sin conexión para verificar tu cuenta antes de suscribirte.',
      'Disable Offline Mode to verify your account before restoring purchases.':
          'Desactiva el modo sin conexión para verificar tu cuenta antes de restaurar compras.',
      'Go Online & Retry': 'Conectar y reintentar',
      'Account verification expired. Re-verify your sign-in to complete the subscription.':
          'La verificación de la cuenta expiró. Vuelve a iniciar sesión para completar la suscripción.',
      'Account verification expired. Re-verify your sign-in to restore purchases.':
          'La verificación de la cuenta expiró. Vuelve a iniciar sesión para restaurar las compras.',
      'Re-verify': 'Volver a verificar',
      'No previous purchases found to restore.':
          'No se encontraron compras anteriores para restaurar.',
      'Welcome to the top! Your Runcyra ELITE account is now active. Enjoy bioenergetic models, your VIP badge, and monthly diamonds.':
          '¡Bienvenido a la cima! Tu cuenta Runcyra ELITE está activa. Disfruta modelos bioenergéticos, insignia VIP y diamantes mensuales.',
      'Your Runcyra PRO account is now active! Enjoy advanced training metrics, premium maps, and Widget Studio.':
          '¡Tu cuenta Runcyra PRO está activa! Disfruta métricas avanzadas, mapas premium y Widget Studio.',
      'Your Runcyra PLUS account is now active! Enjoy a completely ad-free experience with a 2x XP boost.':
          '¡Tu cuenta Runcyra PLUS está activa! Disfruta sin anuncios y con 2x XP.',
      'Welcome to {tier}!': '¡Bienvenido a {tier}!',
      'START RUNNING': 'EMPEZAR A CORRER',
      'Billed annually': 'Facturación anual',
      'Instant access to every feature in your selected plan.':
          'Acceso inmediato a todas las funciones del plan elegido.',
      'Cancel in two taps with no commitments or hidden fees.':
          'Cancela en dos toques, sin compromisos ni cargos ocultos.',
      'Risk-free': 'Sin riesgo',
      'Full subscription control directly in the App Store.':
          'Control total de la suscripción directamente en App Store.',
      'Full subscription control directly in Google Play.':
          'Control total de la suscripción directamente en Google Play.',
      'HOW ACTIVATION WORKS': 'CÓMO FUNCIONA LA ACTIVACIÓN',
      'Could not open the link.': 'No se pudo abrir el enlace.',
      'Absolute athletic peak': 'Cima deportiva absoluta',
      'Step up to elite': 'Da el salto a la élite',
      'Run without distractions': 'Corre sin distracciones',
      'Runcyra ELITE': 'Runcyra ELITE',
      'Exclusive VIP access with bioenergetic analysis, lactate models, and monthly diamonds.':
          'Acceso VIP exclusivo con análisis bioenergético, lactato y diamantes mensuales.',
      'Unlock complete scientific training, premium maps, and unlimited widgets.':
          'Desbloquea entrenamiento científico, mapas premium y widgets ilimitados.',
      'Remove ads and earn XP boosts for every kilometer burned.':
          'Elimina anuncios y gana impulsos de XP en cada kilómetro.',
      'Monthly': 'Mensual',
      'Yearly': 'Anual',
      'See store price': 'Ver precio en tienda',
      '/ year': '/ año',
      '/ month': '/ mes',
      'Restore purchases': 'Restaurar compras',
      'Terms of Use': 'Términos de uso',
      'Manage subscription in App Store': 'Gestionar suscripción en App Store',
      'Manage subscription in Google Play':
          'Gestionar suscripción en Google Play',
      'Subscription information: Payment will be charged to your Apple ID account at confirmation of purchase. Subscription automatically renews unless auto-renew is turned off at least 24 hours before the end of the current billing period. Your account will be charged for renewal within 24 hours prior to the end of the current period. You can manage or cancel your subscription anytime in your App Store account settings.':
          'Información de suscripción: El pago se cargará a tu cuenta de Apple ID al confirmar la compra. Se renovará automáticamente salvo desactivación al menos 24 horas antes del fin del período.',
      'Subscription information: Payment will be charged to your Google Play account at confirmation of purchase. Subscription automatically renews unless auto-renew is turned off at least 24 hours before the end of the current billing period. Your account will be charged for renewal within 24 hours prior to the end of the current period. You can manage or cancel your subscription anytime in your Google Play account settings.':
          'Información de suscripción: El pago se cargará a tu cuenta de Google Play al confirmar la compra. Se renovará automáticamente salvo desactivación al menos 24 horas antes del fin del período.',
      'Secure payment processing • Cancel anytime':
          'Pago seguro • Cancela en cualquier momento',
      'ACTIVATE RUNCYRA ELITE': 'ACTIVAR RUNCYRA ELITE',
      'ACTIVATE RUNCYRA PRO': 'ACTIVAR RUNCYRA PRO',
      'ACTIVATE RUNCYRA PLUS': 'ACTIVAR RUNCYRA PLUS',
      'SIMULATION MODE': 'MODO SIMULACIÓN',
      'Modeled telemetry for educational exploration — pair a live sensor for measured readings.':
          'Telemetría modelada con fines educativos: vincula un sensor en vivo para obtener mediciones reales.',
      'Plan': 'Plan',
      'Routes': 'Rutas',
      'Journal': 'Diario',
      'Add meal': 'Añadir comida',
      'Options': 'Opciones',
      "TODAY'S HYDRATION": 'HIDRATACIÓN DE HOY',
      'Remove hydration log': 'Eliminar registro de hidratación',
      'Meal': 'Comida',
      'Recipes': 'Recetas',
      'Targets': 'Objetivos',
      'RACE NUTRITION & STRATEGY': 'NUTRICIÓN Y ESTRATEGIA DE CARRERA',
      'Carb, gel & hydration calculator':
          'Calculadora de carbohidratos, geles e hidratación',
      'TARGET INTAKE': 'INGESTA OBJETIVO',
      'SWEAT SODIUM': 'SODIO EN SUDOR',
      'Individual': 'Individual',
      'CARB LOADING': 'CARGA DE CARBOHIDRATOS',
      '3 days': '3 días',
      'Race strategy & carbs': 'Estrategia de carrera y carbohidratos',
      'Meal type': 'Tipo de comida',
      'Quantity': 'Cantidad',
      'Recalculated calories:': 'Calorías recalculadas:',
      'SPORTS FUEL • {type}': 'COMBUSTIBLE DEPORTIVO • {type}',
      'Apply targets for today': 'Aplicar objetivos para hoy',
      "Sports targets for today's training have been applied.":
          'Se aplicaron los objetivos deportivos para el entrenamiento de hoy.',
      'Check your connection or try reloading your profile.':
          'Comprueba tu conexión o intenta recargar tu perfil.',
      'My training QR code': 'Mi código QR de entrenamiento',
      'Loading history...': 'Cargando historial...',
      'Loading equipment stats...': 'Cargando estadísticas del equipo...',
      'Custom profile': 'Perfil personalizado',
      'Fitness & recovery, Readiness: {value}':
          'Forma y recuperación, Preparación: {value}',
      'Awaiting data': 'Esperando datos',
      '{count} pairs': '{count} pares',
      'Diagnostics & Tests': 'Diagnóstico y pruebas',
      'Settings & Connected Services': 'Ajustes y servicios conectados',
      '{years} yrs': '{years} años',
      'Change profile photo': 'Cambiar foto de perfil',
      'Edit name': 'Editar nombre',
      'Profile settings': 'Ajustes del perfil',
      'Followers': 'Seguidores',
      'Search settings...': 'Buscar en ajustes...',
      'Clear filter': 'Limpiar filtro',
      'Redirect succeeded, but the authorization code could not be exchanged for an access token:':
          'La redirección se completó, pero no se pudo intercambiar el código de autorización por un token de acceso:',
      'Most common cause: Strava rejected app verification (Client Secret expired or was regenerated on strava.com), or the local backend server is not running.':
          'Causa más común: Strava rechazó la verificación de la aplicación (el Client Secret expiró o se regeneró en strava.com) o el servidor backend local no está en ejecución.',
      'Enter Client Secret': 'Introducir Client Secret',
      'Strava Client Secret': 'Strava Client Secret',
      'Enter the current Client Secret from your Strava developer account (strava.com/settings/api):':
          'Introduce el Client Secret actual de tu cuenta de desarrollador de Strava (strava.com/settings/api):',
      'Paste Client Secret code': 'Pega el código Client Secret',
      'Strava Client Secret saved successfully! Try authorizing again.':
          '¡Strava Client Secret guardado correctamente! Intenta autorizar de nuevo.',
      'Connect {service}': 'Conectar {service}',
      'Choose a pairing method to sync steps, sleep, HRV, and workouts.':
          'Elige un método de vinculación para sincronizar pasos, sueño, VFC y entrenamientos.',
      'Allow access to {service}': 'Permitir acceso a {service}',
      'Sandbox test mode': 'Modo de prueba (Sandbox)',
      '{service} connected successfully (Sandbox mode).':
          '{service} conectado correctamente (modo Sandbox).',
      'Error connecting {service}: {error}':
          'Error al conectar {service}: {error}',
      'Disconnect {service}?': '¿Desconectar {service}?',
      'Stops syncing biometric data and workouts from {service}. Previously stored data in the app will be preserved.':
          'Detiene la sincronización de datos biométricos y entrenamientos de {service}. Los datos guardados previamente en la app se conservarán.',
      'Disconnect {service}': 'Desconectar {service}',
      'No section matches "{query}"': 'Ninguna sección coincide con "{query}"',
      'Help & Support': 'Ayuda y soporte',
      'Support: {email}': 'Soporte: {email}',
      '({sign}{grade}% grade)': '({sign}{grade}% pendiente)',
      '+{km} km added to {name}': '+{km} km añadidos a {name}',
      'AHEAD': 'ADELANTE',
      'AVG PACE': 'RITMO MEDIO',
      'Actionable Nutrition Cues': 'Indicaciones prácticas de nutrición',
      'Active & synced': 'Activo y sincronizado',
      'Active bike for ride': 'Bicicleta activa para la ruta',
      'Active guided route {name}': 'Ruta guiada activa {name}',
      'Active shoes for run': 'Zapatillas activas para correr',
      'Activity': 'Actividad',
      'Add a new bike': 'Añadir nueva bicicleta',
      'Add active shoes': 'Añadir zapatillas activas',
      'Add bike': 'Añadir bicicleta',
      'Add new running shoes': 'Añadir nuevas zapatillas',
      'Add new shoes': 'Añadir nuevas zapatillas',
      'Add running shoes': 'Añadir zapatillas de running',
      'Auto-Pause active — waiting for movement':
          'Auto-Pausa activa — esperando movimiento',
      'Automatically links to recording and wear tracking.':
          'Se vincula automáticamente con el registro y control de desgaste.',
      'BEHIND': 'ATRÁS',
      'Back to workout': 'Volver al entrenamiento',
      'Bike name': 'Nombre de bicicleta',
      'CADENCE': 'CADENCIA',
      'CADENCE METRONOME': 'METRÓNOMO DE CADENCIA',
      'Capture rejected by anti-cheat.': 'Captura rechazada por anti-trampas.',
      'Center map on location': 'Centrar mapa en ubicación',
      'Connect HR chest strap (BLE)': 'Conectar banda FC (BLE)',
      'Discard workout recording': 'Descartar grabación',
      'Distance will be automatically added to the selected bike after saving.':
          'Tras guardar, la distancia se sumará automáticamente a la bicicleta seleccionada.',
      'Distance will be automatically added to the selected shoes after saving.':
          'Tras guardar, la distancia se sumará automáticamente a las zapatillas seleccionadas.',
      'ELEVATION': 'DESNIVEL',
      'EMPIRE EXPANDED!': '¡IMPERIO AMPLIADO!',
      'Elliptical': 'Elíptica',
      'Enable Live Beacon': 'Activar Live Beacon',
      'Export GPX': 'Exportar GPX',
      'Failed to save gear: {error}': 'No se pudo guardar el equipo: {error}',
      'Finish workout?': '¿Finalizar entrenamiento?',
      'Football': 'Fútbol',
      'Free run (no intervals)': 'Carrera libre (sin intervalos)',
      'GPX export failed: {error}': 'Error al exportar GPX: {error}',
      'GPX file does not contain a valid route.':
          'El archivo GPX no contiene una ruta válida.',
      'GPX import failed: {error}': 'Error al importar GPX: {error}',
      'GPX route: {name}': 'Ruta GPX: {name}',
      'Guided route "{name}" active ({km} km)':
          'Ruta guiada "{name}" activa ({km} km)',
      'HEART RATE': 'FRECUENCIA CARDÍACA',
      'Hide map': 'Ocultar mapa',
      'Hike': 'Senderismo',
      'Hold to finish': 'Mantener para finalizar',
      'Hold to finish ({s}s)': 'Mantén para finalizar ({s}s)',
      'Hold to unlock': 'Mantén para desbloquear',
      'Hydration & climate strategy': 'Estrategia de hidratación y clima',
      'Import GPX file': 'Importar archivo GPX',
      'Interrupted run found': 'Carrera interrumpida encontrada',
      'Interval guide': 'Guía de intervalos',
      'LOCKED • AUTO-PAUSE': 'BLOQUEADO • AUTO-PAUSA',
      'Lap (LAP)': 'Vuelta (LAP)',
      'Lap {label} recorded': 'Vuelta {label} registrada',
      'Leave screen': 'Salir de la pantalla',
      'Leave this screen? Recording will continue in the background or you can stop it.':
          '¿Salir de la pantalla? La grabación continuará en segundo plano o puedes detenerla.',
      'Live Beacon ({status})': 'Live Beacon ({status})',
      'Live Beacon requires an active backend and internet connection.':
          'Live Beacon requiere conexión activa al backend e internet.',
      'Live Beacon stopped.': 'Live Beacon detenido.',
      'Live sharing on route': 'Compartir en vivo en ruta',
      'Lock': 'Bloquear',
      'Loop closed • +{area}': 'Circuito cerrado • +{area}',
      'Mountain Bike': 'Bicicleta de montaña',
      'Movement resumed — tracking continues':
          'Movimiento reanudado — continúa el registro',
      'NEW TERRITORY CAPTURED!': '¡NUEVO TERRITORIO CAPTURADO!',
      'Next 1.0 km split: {m} / 1000 m': 'Próximo parcial 1.0 km: {m} / 1000 m',
      'No gear selected': 'Sin equipamiento seleccionado',
      'No saved routes yet. Save one in Route Planner or upload a GPX file above.':
          'Aún no tienes rutas guardadas. Guarda una en el Planificador o sube un archivo GPX arriba.',
      'Off +{m} m': 'Fuera +{m} m',
      'Off route ({meters} m). Return to line.':
          'Fuera de ruta ({meters} m). Vuelve al trazado.',
      'Offline – location not sent': 'Sin conexión – ubicación no enviada',
      'PACE': 'RITMO',
      'PAUSED': 'PAUSADO',
      'Planned route': 'Ruta planificada',
      'Please enter gear name.': 'Introduce el nombre del equipamiento.',
      'RECORDING RUN': 'GRABANDO CARRERA',
      'RUN CADENCE': 'CADENCIA DE CARRERA',
      'Race Pacing Strategizer': 'Estratega de ritmo de carrera',
      'Race pace strategy': 'Estrategia de ritmo de carrera',
      'Recommended lifespan (km)': 'Vida útil recomendada (km)',
      'Remaining {rem} km of {tot} km': 'Restan {rem} km de {tot} km',
      'Rename': 'Renombrar',
      'Rename route': 'Renombrar ruta',
      'Rep {index}/{total}': 'Serie {index}/{total}',
      'Resume': 'Reanudar',
      'Resumed unfinished workout ({km} km). Tap Resume.':
          'Entrenamiento sin terminar restaurado ({km} km). Pulsa Reanudar.',
      'Ride': 'Ciclismo',
      'Route export {name} ({km} km) from RUNCYRA.':
          'Exportación de ruta {name} ({km} km) desde RUNCYRA.',
      'Route name': 'Nombre de la ruta',
      'Rowing': 'Remo',
      'Run': 'Carrera',
      'Running dynamics lab': 'Laboratorio de dinámica',
      'SCREEN LOCKED': 'PANTALLA BLOQUEADA',
      'SPLITS (KM)': 'PARCIALES (KM)',
      'Save gear': 'Guardar equipo',
      'Saved Routes & GPX': 'Rutas guardadas y GPX',
      'Select Distance': 'Seleccionar distancia',
      'Select a route for live map navigation or upload your own GPX.':
          'Elige una ruta para navegación en vivo o sube tu propio GPX.',
      'Select a structured workout with automatic work and recovery countdown.':
          'Elige un entrenamiento estructurado con cuenta atrás automática de series y recuperación.',
      'Select active shoes or bike for recording':
          'Seleccionar zapatillas o bici para grabar',
      'Select interval workout': 'Seleccionar entrenamiento por intervalos',
      'Select saved route or import GPX':
          'Seleccionar ruta guardada o importar GPX',
      'Set as default': 'Establecer por defecto',
      'Share Live Beacon link': 'Compartir enlace Live Beacon',
      'Shoe model': 'Modelo de zapatillas',
      'Show map': 'Mostrar mapa',
      'Skating': 'Patinaje',
      'Skiing': 'Esquí',
      'Smart Hydration & Climate': 'Hidratación inteligente y clima',
      'Snowboarding': 'Snowboard',
      'Stay': 'Quedarse',
      'Stealing from rival +{area}': 'Quitando al rival +{area}',
      'Stop Live Beacon': 'Detener Live Beacon',
      'Stops GPS recording and saves the workout to your journal ({km} km, {duration}).':
          'Detiene la grabación GPS y guarda el entrenamiento en tu diario ({km} km, {duration}).',
      'Strategy Blueprint': 'Plan de estrategia',
      'Strength Training': 'Entrenamiento de fuerza',
      'Swim': 'Natación',
      'Switch map to dark mode': 'Cambiar mapa a modo oscuro',
      'Switch map to light mode': 'Cambiar mapa a modo claro',
      'Sync error': 'Error de sincronización',
      'Syncing location...': 'Sincronizando ubicación...',
      'TARGET PACE (PACER)': 'RITMO OBJETIVO (PACER)',
      'TERRITORY STOLEN FROM RIVAL!': '¡TERRITORIO ROBADO AL RIVAL!',
      'TIME': 'TIEMPO',
      'Tactical race plan': 'Plan táctico de carrera',
      'Target Time': 'Tiempo objetivo',
      'Target {pace}': 'Objetivo {pace}',
      'To close: {m} m • ~{area}': 'Para cerrar: {m} m • ~{area}',
      'Track 400m tactics': 'Táctica en pista 400m',
      'Trail Run': 'Trail running',
      'VOICE AI COACH': 'ENTRENADOR DE VOZ IA',
      'Voice AI coach disabled': 'Entrenador de voz IA desactivado',
      'Voice AI coach enabled (splits & pace cues)':
          'Entrenador de voz IA activado (parciales y ritmo)',
      'Voice AI coach off': 'Entrenador de voz IA apagado',
      'Voice AI coach on': 'Entrenador de voz IA encendido',
      'Walk': 'Caminata',
      'Warning, you are off the planned route!':
          '¡Atención, te saliste de la ruta planificada!',
      'Wind aero radar': 'Radar aero de viento',
      'Workout': 'Entrenamiento',
      'Workout options': 'Opciones del entrenamiento',
      'Workout recording in progress': 'Grabación en curso',
      'Yes, finish & save': 'Sí, finalizar y guardar',
      'Yoga': 'Yoga',
      'e.g. Canyon Aeroad CF': 'p. ej., Canyon Aeroad CF',
      'e.g. Nike Pegasus 41': 'p. ej., Nike Pegasus 41',
      '{count} splits': '{count} parciales',
      '{meters} m left in interval': 'Quedan {meters} m del intervalo',
      '{meters} meters remaining!': '¡Quedan {meters} metros!',
      '{name} is cheering you on!': '¡{name} te anima!',
      '{name} saved and set for this workout':
          '{name} guardado y asignado para este entrenamiento',
      '{s}s ahead of target pace': '{s}s por delante del ritmo objetivo',
      '{s}s behind target pace': '{s}s por detrás del ritmo objetivo',
    },
  };

  /// Source strings that have an entry for [languageCode].
  ///
  /// Exposed so a test can walk every translation rather than spot-checking a
  /// handful, which is how more than half of the Czech strings ended up with
  /// their diacritics stripped without anything noticing.
  @visibleForTesting
  /// Which plural form [count] takes, as an index into a `one|few|many` key.
  ///
  /// Czech: 1 is "one", 2–4 are "few", 0 and 5+ are "many". English, German and
  /// Spanish only distinguish one from the rest, so they map 2–4 onto the same
  /// form as 5+ by repeating it in the translation.
  static int pluralIndex(int count) {
    final n = count.abs();
    if (n == 1) return 0;
    if (n >= 2 && n <= 4) return 1;
    return 2;
  }

  /// Placeholders that appear in [source] but not in its [languageCode]
  /// translation — each one silently drops a value at runtime.
  static Iterable<String> debugMissingPlaceholders(
    String source,
    String languageCode,
  ) {
    final pattern = RegExp(r'\{([A-Za-z_][A-Za-z0-9_]*)\}');
    final translated = AppStrings(languageCode).text(source);
    final inSource = pattern.allMatches(source).map((m) => m.group(1)!).toSet();
    final inTranslation = pattern
        .allMatches(translated)
        .map((m) => m.group(1)!)
        .toSet();
    return inSource.difference(inTranslation);
  }

  static Iterable<String> debugTranslatedSources(String languageCode) {
    return _translations[languageCode]?.keys ?? const <String>[];
  }

  /// The dynamic substring-replacement values for a language.
  ///
  /// Exposed so tests can check this list too. It is a second, much larger
  /// translation table than [_translations], and a spelling guard that only
  /// walks the exact-match map silently misses every entry in here.
  /// The source keys of the dynamic substring table, paired with
  /// [debugDynamicReplacements] by position.
  static Iterable<String> debugDynamicReplacementKeys(String languageCode) {
    final list = switch (languageCode) {
      'cs' => _csReplacements,
      'de' => _deReplacements,
      'es' => _esReplacements,
      _ => const <MapEntry<Pattern, String>>[],
    };
    return list.map((entry) => entry.key.toString());
  }

  static Iterable<String> debugDynamicReplacements(String languageCode) {
    final list = switch (languageCode) {
      'cs' => _csReplacements,
      'de' => _deReplacements,
      'es' => _esReplacements,
      _ => const <MapEntry<Pattern, String>>[],
    };
    return list.map((entry) => entry.value);
  }

  /// Memoised results, keyed by language then source string.
  ///
  /// A source that misses the exact-match map falls through to
  /// [_translateDynamic], which runs ~300 anchored regular expressions over the
  /// string. Measured on this table that costs **~800 µs per call** against
  /// ~1.5 µs for an exact hit — so twenty untranslated strings on screen spend a
  /// whole 16 ms frame budget in the translator, and a string inside an
  /// `itemBuilder` pays it again for every row of every rebuild.
  ///
  /// The tables are compile-time constants, so a result can never go stale and
  /// the only risk is unbounded growth. The cache is capped and cleared wholesale
  /// when it fills; the working set of UI strings is far below the cap, so in
  /// practice it fills once and never evicts.
  static const int _maxCacheEntries = 4096;
  static final Map<String, Map<String, String>> _textCache =
      <String, Map<String, String>>{};

  String text(String fallbackEnglish) {
    final cached = _textCache[_languageCode]?[fallbackEnglish];
    if (cached != null) return cached;

    final result = _computeText(fallbackEnglish);

    final perLanguage = _textCache.putIfAbsent(
      _languageCode,
      () => <String, String>{},
    );
    if (perLanguage.length >= _maxCacheEntries) perLanguage.clear();
    perLanguage[fallbackEnglish] = result;

    return result;
  }

  static final Map<String, String> _czechToEnglish = _buildCzechToEnglish();

  static Map<String, String> _buildCzechToEnglish() {
    final map = <String, String>{};
    final cs = _translations['cs'];
    if (cs != null) {
      for (final entry in cs.entries) {
        if (entry.key != entry.value &&
            !entry.value.contains('|') &&
            !entry.value.contains('{') &&
            !map.containsKey(entry.value)) {
          map[entry.value] = entry.key;
        }
      }
    }
    return map;
  }

  String _computeText(String fallbackEnglish) {
    final englishOverride = _englishSourceOverrides[fallbackEnglish];
    if (_languageCode == 'en' && englishOverride != null) {
      return englishOverride;
    }
    if (_languageCode == 'en') {
      final reverse = _czechToEnglish[fallbackEnglish];
      if (reverse != null) {
        return reverse;
      }
    }
    final exact = _translations[_languageCode]?[fallbackEnglish];
    if (exact != null) {
      return exact;
    }
    return _translateDynamic(fallbackEnglish);
  }

  /// Drop every memoised result. Only tests need this — the tables are const.
  @visibleForTesting
  static void debugClearTextCache() => _textCache.clear();

  String _translateDynamic(String value) {
    switch (_languageCode) {
      case 'cs':
        return _applyReplacements(value, _csReplacements);
      case 'de':
        return _applyReplacements(value, _deReplacements);
      case 'es':
        return _applyReplacements(value, _esReplacements);
      default:
        return value;
    }
  }

  static final List<MapEntry<Pattern, String>> _esReplacements =
      <MapEntry<Pattern, String>>[
        MapEntry('Record route live with GPS', 'Grabar ruta en vivo con GPS'),
        MapEntry('Import route from file', 'Importar ruta desde archivo'),
        MapEntry('Route recorded successfully', 'Ruta grabada con éxito'),
        MapEntry('Command Deck', 'Panel de mando'),
        MapEntry('Story Export', 'Exportar historia'),
        MapEntry('Export week to calendar', 'Exportar semana al calendario'),
        MapEntry('Calendar synced', 'Calendario sincronizado'),
        MapEntry('Open overlays', 'Abrir capas'),
        MapEntry('Download overlays', 'Descargar capas'),
        MapEntry('Share', 'Compartir'),
        MapEntry('Track me', 'Seguirme'),
        MapEntry('Territory', 'Territorio'),
        MapEntry('Hexes', 'Hexágonos'),
        MapEntry('Loops', 'Bucles'),
        MapEntry('Hiking', 'Senderismo'),
        MapEntry('Everything', 'Todo'),
        MapEntry('Bike', 'Bicicleta'),
        MapEntry('Run', 'Carrera'),
        MapEntry('Save PNG', 'Guardar PNG'),
        MapEntry('Ready', 'Listo'),
        MapEntry('Completed', 'Completado'),
        MapEntry('Planned', 'Planificado'),
      ];

  /// Word-boundary form of a plain-text replacement key, cached per list.
  ///
  /// These lists are substring replacements, and 165 of the Czech keys are
  /// eight characters or shorter — 'Fat', 'day', 'Men', 'All', 'Run', 'Add'.
  /// A bare `replaceAll` therefore rewrote the *inside* of ordinary words, so a
  /// Czech user reading an untranslated string saw 'Fatigue' as 'Tukyigue',
  /// 'Monday' as 'Monden' and 'Runner' as 'Behner'. Anchoring each key to word
  /// boundaries leaves such words alone: untranslated English is a gap, but
  /// mangled half-Czech is a defect.
  ///
  /// A key is only anchored on the side that actually ends in a word character,
  /// so keys like 'each.' still match.
  static final Map<
    List<MapEntry<Pattern, String>>,
    List<MapEntry<Pattern, String>>
  >
  _boundedCache =
      <List<MapEntry<Pattern, String>>, List<MapEntry<Pattern, String>>>{};

  static final RegExp _startsWithWordChar = RegExp(r'^\w');
  static final RegExp _endsWithWordChar = RegExp(r'\w$');

  static List<MapEntry<Pattern, String>> _bounded(
    List<MapEntry<Pattern, String>> replacements,
  ) {
    return _boundedCache.putIfAbsent(replacements, () {
      // Longest key first, so 'Save PNG' wins over 'Save'. Sorting once and
      // caching also takes a 300-entry sort off every translated string.
      final ordered = <MapEntry<Pattern, String>>[...replacements]
        ..sort(
          (a, b) => b.key.toString().length.compareTo(a.key.toString().length),
        );
      return ordered
          .map((entry) {
            final key = entry.key;
            if (key is! String) return entry;
            final prefix = _startsWithWordChar.hasMatch(key) ? r'\b' : '';
            final suffix = _endsWithWordChar.hasMatch(key) ? r'\b' : '';
            return MapEntry<Pattern, String>(
              RegExp('$prefix${RegExp.escape(key)}$suffix'),
              entry.value,
            );
          })
          .toList(growable: false);
    });
  }

  static String _applyReplacements(
    String value,
    List<MapEntry<Pattern, String>> replacements,
  ) {
    var result = value;
    for (final replacement in _bounded(replacements)) {
      result = result.replaceAll(replacement.key, replacement.value);
    }
    return result;
  }

  String settingsLanguageChanged(String languageName) {
    switch (_languageCode) {
      case 'cs':
        return 'Jazyk aplikace zmenen na $languageName.';
      case 'de':
        return 'Die App-Sprache wurde zu $languageName gewechselt.';
      default:
        return 'App language changed to $languageName.';
    }
  }

  String stravaConnectedImported(int importedCount) {
    switch (_languageCode) {
      case 'cs':
        return importedCount > 0
            ? 'Strava byla pripojena. Importovano $importedCount aktivit.'
            : 'Strava byla pripojena. Uvodni synchronizace byla spustena automaticky.';
      case 'de':
        return importedCount > 0
            ? 'Strava wurde verbunden. $importedCount Aktivitaten wurden importiert.'
            : 'Strava wurde verbunden. Die erste Synchronisierung wurde automatisch gestartet.';
      default:
        return importedCount > 0
            ? 'Strava connected. Imported $importedCount activities.'
            : 'Strava connected. Initial sync started automatically.';
    }
  }

  String failedToConnect(Object error) {
    switch (_languageCode) {
      case 'cs':
        return 'Pripojeni se nezdarilo: $error';
      case 'de':
        return 'Verbindung fehlgeschlagen: $error';
      default:
        return 'Failed to connect: $error';
    }
  }

  String googleSignInFailed(Object error) {
    switch (_languageCode) {
      case 'cs':
        return 'Prihlaseni pres Google selhalo: $error';
      case 'de':
        return 'Google-Anmeldung fehlgeschlagen: $error';
      default:
        return 'Google sign-in failed: $error';
    }
  }

  String signOutFailed(Object error) {
    switch (_languageCode) {
      case 'cs':
        return 'Odhlaseni selhalo: $error';
      case 'de':
        return 'Abmeldung fehlgeschlagen: $error';
      default:
        return 'Sign-out failed: $error';
    }
  }

  String restoreFailed(Object error) {
    switch (_languageCode) {
      case 'cs':
        return 'Obnova selhala: $error';
      case 'de':
        return 'Wiederherstellung fehlgeschlagen: $error';
      default:
        return 'Restore failed: $error';
    }
  }

  static final List<MapEntry<Pattern, String>>
  _csReplacements = <MapEntry<Pattern, String>>[
    MapEntry('Record route live with GPS', 'Zaznamenat trasu živě přes GPS'),
    MapEntry('Import route from file', 'Importovat trasu ze souboru'),
    MapEntry('Route recorded successfully', 'Trasa byla úspěšně zaznamenána'),
    MapEntry('You sent Kudos to', 'Poslal(a) jste Kudos uživateli'),
    MapEntry(
      '🔄 Gear Rotation Recommendation',
      '🔄 Chytré střídání (Gear Rotation)',
    ),
    MapEntry(
      'We recommend rotating your shoes: Use the fast ',
      'Doporučujeme střídat obuv: Rychlý model ',
    ),
    MapEntry(
      ' (carbon-plated) for tempo workouts and races. For recovery and long runs, choose the cushioned ',
      ' (karbonový plát) využívejte na tempové tréninky a závody. Pro regenerační a objemové běhy zvolte tlumivý model ',
    ),
    MapEntry(
      'Win condition: finish the day more recovered than you started it.',
      'Dnes udělej tohle: Zaměř se na regeneraci a dokonči den odpočatější.',
    ),
    MapEntry(
      'Win condition: complete the key session without stealing freshness from the next race signal.',
      'Dnes udělej tohle: Dokonči klíčový trénink, aniž bys obětoval čerstvost pro příští závod.',
    ),
    MapEntry(
      'Win condition: log one meaningful session and keep enough energy to repeat tomorrow.',
      'Dnes udělej tohle: Odtrénuj jednu kvalitní lekci a ponech si dostatek energie na zítřek.',
    ),
    MapEntry(
      'Win condition: back the work with cleaner fuel timing before the day ends.',
      'Dnes udělej tohle: Podpoř dnešní trénink správným načasováním jídla.',
    ),
    MapEntry(
      'Win condition: convert today’s signal into momentum for the rest of the week.',
      'Dnes udělej tohle: Proměň dnešní úsilí v impuls pro zbytek týdenního tréninku.',
    ),
    MapEntry('Command Deck', 'Ovládací panel'),
    MapEntry('Story Export', 'Story export'),
    MapEntry('Export week to calendar', 'Exportovat týden do kalendáře'),
    MapEntry(
      'Coach week exported into the training calendar.',
      'Trénink na týden byl exportován do tréninkového kalendáře.',
    ),
    MapEntry(
      'Coach rebuilt the week from your availability and data.',
      'Kouč přestavěl týden podle tvé dostupnosti a dat.',
    ),
    MapEntry('Calendar synced', 'Kalendář synchronizován'),
    MapEntry('Could not export overlay', 'Export overlaye se nepovedl'),
    MapEntry('Story export failed', 'Story export se nepovedl'),
    MapEntry('Overlay export cancelled.', 'Export overlaye byl zrušen.'),
    MapEntry('Could not launch URL', 'URL se nepodařilo otevřít'),
    MapEntry('Open overlays', 'Otevřít overlaye'),
    MapEntry('Download overlays', 'Stáhnout overlaye'),
    MapEntry('Share', 'Sdílet'),
    MapEntry('Track me', 'Sledovat mě'),
    MapEntry('Light text', 'Světlý text'),
    MapEntry('Font size', 'Velikost písma'),
    MapEntry('Column count', 'Počet sloupců'),
    MapEntry('Calculating hexes', 'Počítám hexy'),
    MapEntry('Territory', 'Území'),
    MapEntry('Hexes', 'Hexy'),
    MapEntry('Loops', 'Smyčky'),
    MapEntry('Hiking', 'Turistické'),
    MapEntry('Everything', 'Vše'),
    MapEntry('Bike', 'Kolo'),
    MapEntry('Run', 'Běh'),
    MapEntry('Cycle detail', 'Cyklo detail'),
    MapEntry('Cycle paths', 'Cyklostezky'),
    MapEntry('Map stats', 'Statistiky mapy'),
    MapEntry('Save PNG', 'Uložit PNG'),
    MapEntry('Open', 'Otevřít'),
    MapEntry(
      'Export route summary and splits to PNG.',
      'Export souhrnu, trasy a splitu do PNG.',
    ),
    MapEntry('Open overlay', 'Otevřít overlaye'),
    MapEntry('Share overlay was cancelled.', 'Sdílení overlaye bylo zrušeno.'),
    MapEntry('Sharing overlay failed', 'Sdílení overlaye se nepovedlo'),
    MapEntry('Level', 'Úroveň'),
    MapEntry('phase', 'fáze'),
    MapEntry('active zones', 'aktivních zón'),
    MapEntry('remaining to target', 'zbývá do cíle'),
    MapEntry('goal', 'cíl'),
    MapEntry('left today', 'zbývá dnes'),
    MapEntry('claimed', 'vyzvednuto'),
    MapEntry('earned', 'získáno'),
    MapEntry('reward', 'odměna'),
    MapEntry('rewards', 'odměny'),
    MapEntry('Support', 'Podpora'),
    MapEntry('Revenue support', 'Podpora příjmů'),
    MapEntry('Player reward', 'Hráčská odměna'),
    MapEntry('XP boost', 'XP bonus'),
    MapEntry('Daily cap reached', 'Dnešní limit dosažen'),
    MapEntry('Watch rewarded ad', 'Sledovat odměněné video'),
    MapEntry('Preparing ad...', 'Připravuji reklamu...'),
    MapEntry('Ready to launch', 'Připraveno ke spuštění'),
    MapEntry('Stand by', 'Vyčkej'),
    MapEntry('Limit reached', 'Limit dosažen'),
    MapEntry('Reset soon', 'Brzké obnoven'),
    MapEntry('Golden claim', 'Zlatá odměna'),
    MapEntry('Daily completion', 'Denní dokončení'),
    MapEntry('Next reward', 'Dalsi odměna'),
    MapEntry('Claimed today', 'Dnes vyzvednuto'),
    MapEntry('Left today', 'Dnes zbývá'),
    MapEntry('Reset in', 'Obnova za'),
    MapEntry('Watch ad', 'Sledovat reklamu'),
    MapEntry('Challenge Wall', 'Stěna výzev'),
    MapEntry('Campaigns', 'Kampaně'),
    MapEntry('Campaign Feed', 'Kampaňový feed'),
    MapEntry('Chronicle', 'Kronika'),
    MapEntry('Districts', 'Distrikty'),
    MapEntry('Exhibits', 'Exponáty'),
    MapEntry('Museum', 'Muzeum'),
    MapEntry('Laboratory', 'Laboratoř'),
    MapEntry('Runner Shop', 'Obchod běžce'),
    MapEntry('Upgrade Lab', 'Upgrade laboratoře'),
    MapEntry('Stadium Gate', 'Brána stadionu'),
    MapEntry('Current zone', 'Aktuální zóna'),
    MapEntry('Campus time', 'Čas kampusu'),
    MapEntry('Runner state', 'Stav běžce'),
    MapEntry('Current streak', 'Aktuální streak'),
    MapEntry('Daily reward ladder', 'Denní žebříček odměn'),
    MapEntry('Free XP', 'Free XP'),
    MapEntry('Latest first', 'Nejnovější první'),
    MapEntry('Featured first', 'Doporučené první'),
    MapEntry('Latest', 'Nejnovější'),
    MapEntry('Overview', 'Přehled'),
    MapEntry('Challenges', 'Výzvy'),
    MapEntry('Rankings', 'Žebříčky'),
    MapEntry('Game', 'Hra'),
    MapEntry('Leaderboard', 'Žebříček'),
    MapEntry('Top 200 by level', 'Top 200 podle levelu'),
    MapEntry('Around your current position', 'Okolí tvé aktuální pozice'),
    MapEntry('Waiting for live players', 'Čekání na živě hráče'),
    MapEntry('Live ladder', 'Živý žebříček'),
    MapEntry(
      'Local ladder (waiting for server)',
      'Lokální žebříček (čekání na server)',
    ),
    MapEntry('You', 'Ty'),
    MapEntry('Focus Event', 'Hlavní disciplína'),
    MapEntry('Focus event', 'Hlavní disciplína'),
    MapEntry('Readiness', 'Připravenost'),
    MapEntry('Load', 'Zátěž'),
    MapEntry('Coach picks', 'Coach tipy'),
    MapEntry(
      'Swipe through the workouts the coach thinks matter most right now.',
      'Přejížděj mezi tréninky, které kouč právě teď považuje za nejdůležitější.',
    ),
    MapEntry('Easier', 'Snazší'),
    MapEntry('Low stress', 'Nízký stres'),
    MapEntry('Balanced', 'Střed'),
    MapEntry('Best fit', 'Nejlepší fit'),
    MapEntry('Challenge', 'Výzva'),
    MapEntry('Harder', 'Těžší'),
    MapEntry('Variety', 'Různorodé'),
    MapEntry('Fresh stimulus', 'Nový stimul'),
    MapEntry(
      'Cleaner recovery options without losing momentum.',
      'Cistejsi regeneracni volby bez ztraty momenta.',
    ),
    MapEntry(
      'Sessions near your current normal load and rhythm.',
      'Tréninky blízko tvé běžné zátěže a rytmu.',
    ),
    MapEntry(
      'Bigger stimulus only when the week can absorb it.',
      'Větší stimul jen když ho týden dokáže vstřebat.',
    ),
    MapEntry(
      'New movement patterns that support running durability.',
      'Nové pohybové vzorce, které podpoří běžeckou odolnost.',
    ),
    MapEntry('picks', 'tipů'),
    MapEntry('Sharpen readiness', 'Zpřesnit připravenost'),
    MapEntry('Send to calendar', 'Poslat do kalendáře'),
    MapEntry('Fans', 'Fanoušci'),
    MapEntry('Prestige', 'Prestiž'),
    MapEntry('Energy', 'Energie'),
    MapEntry('Form', 'Forma'),
    MapEntry('Morale', 'Morálka'),
    MapEntry('Settings', 'Nastavení'),
    MapEntry('Athletics', 'Atletika'),
    MapEntry('Profile', 'Profil'),
    MapEntry('Training', 'Trénink'),
    MapEntry('Nutrition', 'Výživa'),
    MapEntry('Game mode', 'Herní režim'),
    MapEntry('Main', 'Hlavní'),
    MapEntry('Account', 'Účet'),
    MapEntry('ACCOUNT', 'ÚČET'),
    MapEntry('Connected Apps', 'Propojené aplikace'),
    MapEntry('CONNECTED APPS', 'PROPOJENÉ APLIKACE'),
    MapEntry('About', 'O aplikaci'),
    MapEntry('ABOUT', 'O APLIKACI'),
    MapEntry('General', 'Obecné'),
    MapEntry('GENERAL', 'OBECNÉ'),
    MapEntry('Language', 'Jazyk'),
    MapEntry('Privacy Policy', 'Zásady ochrany soukromí'),
    MapEntry('Terms of Service', 'Podmínky použití'),
    MapEntry('Version', 'Verze'),
    MapEntry('Connected', 'Připojeno'),
    MapEntry('Disconnected', 'Odpojeno'),
    MapEntry('Connect', 'Připojit'),
    MapEntry('Disconnect', 'Odpojit'),
    MapEntry('Google account', 'Google účet'),
    MapEntry('Google Sign-In', 'Přihlášení přes Google'),
    MapEntry('Google', 'Google'),
    MapEntry('Strava', 'Strava'),
    MapEntry('Backup', 'Záloha'),
    MapEntry('Diagnostics', 'Diagnostika'),
    MapEntry('Restore', 'Obnovit'),
    MapEntry('Cloud', 'Cloud'),
    MapEntry('Local', 'Lokální'),
    MapEntry('sync', 'synchronizace'),
    MapEntry('Sync', 'Synchronizace'),
    MapEntry('Refresh', 'Obnovit'),
    MapEntry('Refreshing', 'Obnovování'),
    MapEntry('Loading', 'Načítání'),
    MapEntry('loading', 'načítání'),
    MapEntry('Error', 'Chyba'),
    MapEntry('error', 'chyba'),
    MapEntry('failed', 'selhalo'),
    MapEntry('Failed', 'Selhalo'),
    MapEntry('saved', 'uloženo'),
    MapEntry('Saved', 'Uloženo'),
    MapEntry('Delete', 'Smazat'),
    MapEntry('Remove', 'Odebrat'),
    MapEntry('Edit', 'Upravit'),
    MapEntry('Update', 'Aktualizovat'),
    MapEntry('Add', 'Přidat'),
    MapEntry('Create', 'Vytvořit'),
    MapEntry('Save', 'Uložit'),
    MapEntry('Cancel', 'Zrušit'),
    MapEntry('Close', 'Zavřít'),
    MapEntry('Open', 'Otevřít'),
    MapEntry('Done', 'Hotovo'),
    MapEntry('Search', 'Hledat'),
    MapEntry('Filter', 'Filtr'),
    MapEntry('Filters', 'Filtry'),
    MapEntry('Clear', 'Vymazat'),
    MapEntry('Overview', 'Přehled'),
    MapEntry('Summary', 'Souhrn'),
    MapEntry('Details', 'Detaily'),
    MapEntry('Status', 'Stav'),
    MapEntry('Today', 'Dnes'),
    MapEntry('Week', 'Týden'),
    MapEntry('Month', 'Měsíc'),
    MapEntry('Year', 'Rok'),
    MapEntry('Day', 'Den'),
    MapEntry('days', 'dní'),
    MapEntry('day', 'den'),
    MapEntry('hours', 'hodin'),
    MapEntry('hour', 'hodina'),
    MapEntry('minutes', 'minut'),
    MapEntry('minute', 'minuta'),
    MapEntry('Activity', 'Aktivita'),
    MapEntry('activity', 'aktivita'),
    MapEntry('Activities', 'Aktivity'),
    MapEntry('activities', 'aktivit'),
    MapEntry('Workout', 'Trénink'),
    MapEntry('Distance', 'Vzdálenost'),
    MapEntry('Duration', 'Trvání'),
    MapEntry('Pace', 'Tempo'),
    MapEntry('Power', 'Výkon'),
    MapEntry('Speed', 'Rychlost'),
    MapEntry('Heart Rate', 'Tepová frekvence'),
    MapEntry('Calories', 'Kalorie'),
    MapEntry('Protein', 'Bílkoviny'),
    MapEntry('Carbohydrates', 'Sacharidy'),
    MapEntry('Carbs', 'Sacharidy'),
    MapEntry('Fat', 'Tuky'),
    MapEntry('Hydration', 'Hydratace'),
    MapEntry('Water', 'Voda'),
    MapEntry('Meal', 'Jídlo'),
    MapEntry('Meals', 'Jídla'),
    MapEntry('Fitness Cookbook', 'Fitness kuchařka'),
    MapEntry('Breakfast', 'Snídaně'),
    MapEntry('Snack', 'Svačina'),
    MapEntry('Lunch', 'Oběd'),
    MapEntry('Dinner', 'Večeře'),
    MapEntry('Dessert / Buchta', 'Dezert / Buchta'),
    MapEntry('Pre-workout', 'Před tréninkem'),
    MapEntry('Post-workout', 'Po tréninku'),
    MapEntry('All', 'Vše'),
    MapEntry('All types', 'Všechny typy'),
    MapEntry('High protein', 'Vysoký obsah bílkovin'),
    MapEntry('Quick', 'Rychle'),
    MapEntry('Meal prep', 'Meal prep'),
    MapEntry('Lean', 'Lehké'),
    MapEntry('Vegetarian', 'Vegetariánské'),
    MapEntry('Sweet', 'Sladké'),
    MapEntry('Recovery', 'Recovery'),
    MapEntry('Comfort', 'Comfort'),
    MapEntry('Any time', 'Kdykoliv'),
    MapEntry('Goal', 'Cíl'),
    MapEntry('Time', 'Čas'),
    MapEntry(
      'Build meals that are actually good.',
      'Skládej jídla, která jsou opravdu dobrá.',
    ),
    MapEntry(
      'Pick breakfast, snack, lunch, dinner, dessert or workout meals, narrow it down by goal and time, then save 1 serving straight to Library.',
      'Vyber snídani, svačinu, oběd, večeři, dezert nebo workout jídlo, zfiltruj podle cíle a času a ulož 1 porci rovnou do knihovny.',
    ),
    MapEntry(
      'Search chicken, oats, sweet, pasta...',
      'Hledej chicken, oats, sweet, pasta...',
    ),
    MapEntry(
      'No recipes match this filter yet. Try a different category, a softer goal filter or a shorter search.',
      'Tomuto filtru zatim neodpovida zadny recept. Zkus jinou kategorii, mirnejsi cil nebo kratsi hledani.',
    ),
    MapEntry('Saved', 'Uloženo'),
    MapEntry('Save 1 serving', 'Uložit 1 porci'),
    MapEntry('Eat now', 'Sníst teď'),
    MapEntry(
      'was saved to Library as 1 serving.',
      'byl ulozen do knihovny jako 1 porce.',
    ),
    MapEntry('Library connection', 'Propojení s knihovnou'),
    MapEntry(
      'This recipe is already stored in Library as 1 serving. From there the user can log it straight into the day.',
      'Tento recept už je uložen v knihovně jako 1 porce. Odtud ho jde rovnou zapsat do dne.',
    ),
    MapEntry(
      'Save 1 serving to Library and it becomes a quick-log meal with all nutrition values pre-filled.',
      'Uloz 1 porci do knihovny a bude z toho rychle zapisovatelne jidlo s predvyplnenymi hodnotami.',
    ),
    MapEntry('Already in Library', 'Už je v knihovně'),
    MapEntry('Nutrition', 'Výživové hodnoty'),
    MapEntry('Per serving', 'Na porci'),
    MapEntry('Whole recipe', 'Celý recept'),
    MapEntry('Serving size', 'Velikost porce'),
    MapEntry('Recipe weight', 'Hmotnost receptu'),
    MapEntry('Portions', 'Porce'),
    MapEntry('Ingredients', 'Ingredience'),
    MapEntry('Procedure', 'Postup'),
    MapEntry('Why this works', 'Proč to funguje'),
    MapEntry('items', 'položek'),
    MapEntry('servings', 'porce'),
    MapEntry('serving', 'porce'),
    MapEntry('portion', 'porce'),
    MapEntry('protein', 'bílkovin'),
    MapEntry('carbs', 'sacharidů'),
    MapEntry('fat', 'tuků'),
    MapEntry('Divide into', 'Rozděl do'),
    MapEntry(', about ', ', asi '),
    MapEntry('each.', 'každá.'),
    MapEntry('Food', 'Potravina'),
    MapEntry('Drink', 'Nápoj'),
    MapEntry('Supplement', 'Doplněk'),
    MapEntry('Routine', 'Rutina'),
    MapEntry('Target', 'Cíl'),
    MapEntry('Goal', 'Cíl'),
    MapEntry('Goals', 'Cíle'),
    MapEntry('Plan', 'Plán'),
    MapEntry('Roadmap', 'Plán'),
    MapEntry('Coach', 'Kouč'),
    MapEntry('Review', 'Revize'),
    MapEntry('Notes', 'Poznámky'),
    MapEntry('Note', 'Poznámka'),
    MapEntry('Record', 'Rekord'),
    MapEntry('Records', 'Rekordy'),
    MapEntry('Badge', 'Odznak'),
    MapEntry('Badges', 'Odznaky'),
    MapEntry('Equipment', 'Vybavení'),
    MapEntry('Zone', 'Zóna'),
    MapEntry('Zones', 'Zóny'),
    MapEntry('News', 'Novinky'),
    MapEntry('Athletes', 'Atleti'),
    MapEntry('Athlete', 'Atlet'),
    MapEntry('Women', 'Ženy'),
    MapEntry('Men', 'Muži'),
    MapEntry('Ready', 'Připraveno'),
    MapEntry('completed', 'dokončeno'),
    MapEntry('Completed', 'Dokončeno'),
    MapEntry('planned', 'plánováno'),
    MapEntry('Planned', 'Plánováno'),
    MapEntry('No data found', 'Nebyla nalezena žádná data'),
    MapEntry('Try Refreshing', 'Zkuste obnovit'),
    MapEntry('Customize', 'Přizpůsobit'),
    MapEntry('Edit card details', 'Upravit detaily karty'),
    MapEntry('Platform / Layout', 'Rozvržení / Platforma'),
    MapEntry('Accent Color', 'Barva akcentu'),
    MapEntry('Headline / Title', 'Titulek karty'),
    MapEntry('Narrative / Body', 'Příběh / Text'),
    MapEntry('Next Action', 'Další krok'),
    MapEntry('Save changes', 'Uložit změny'),
    MapEntry('Share customized PNG', 'Sdílet upravené PNG'),
  ];

  static final List<MapEntry<Pattern, String>>
  _deReplacements = <MapEntry<Pattern, String>>[
    MapEntry('Record route live with GPS', 'Route live mit GPS aufzeichnen'),
    MapEntry('Import route from file', 'Route aus Datei importieren'),
    MapEntry('Route recorded successfully', 'Route erfolgreich aufgezeichnet'),
    MapEntry('🔄 Gear Rotation Recommendation', '🔄 Schuhrotation-Empfehlung'),
    MapEntry(
      'We recommend rotating your shoes: Use the fast ',
      'Wir empfehlen, Ihre Schuhe zu wechseln: Verwenden Sie das schnelle Modell ',
    ),
    MapEntry(
      ' (carbon-plated) for tempo workouts and races. For recovery and long runs, choose the cushioned ',
      ' (Karbonplatte) für Tempoläufe und Wettkämpfe. Für Erholungs- und Dauerläufe wählen Sie das gedämpfte Modell ',
    ),
    MapEntry('Command Deck', 'Kommandodeck'),
    MapEntry('Story Export', 'Story-Export'),
    MapEntry('Export week to calendar', 'Woche in Kalender exportieren'),
    MapEntry(
      'Coach week exported into the training calendar.',
      'Die Coach-Woche wurde in den Trainingskalender exportiert.',
    ),
    MapEntry(
      'Coach rebuilt the week from your availability and data.',
      'Der Coach hat die Woche anhand deiner Verfugbarkeit und Daten neu aufgebaut.',
    ),
    MapEntry('Calendar synced', 'Kalender synchronisiert'),
    MapEntry(
      'Could not export overlay',
      'Overlay konnte nicht exportiert werden',
    ),
    MapEntry('Story export failed', 'Story-Export fehlgeschlagen'),
    MapEntry('Overlay export cancelled.', 'Overlay-Export wurde abgebrochen.'),
    MapEntry('Could not launch URL', 'URL konnte nicht geoffnet werden'),
    MapEntry('Open overlays', 'Overlays offnen'),
    MapEntry('Download overlays', 'Overlays herunterladen'),
    MapEntry('Share', 'Teilen'),
    MapEntry('Track me', 'Mir folgen'),
    MapEntry('Light text', 'Heller Text'),
    MapEntry('Font size', 'Schriftgrosse'),
    MapEntry('Column count', 'Spaltenanzahl'),
    MapEntry('Calculating hexes', 'Hexes werden berechnet'),
    MapEntry('Territory', 'Gebiet'),
    MapEntry('Hexes', 'Hexes'),
    MapEntry('Loops', 'Schleifen'),
    MapEntry('Hiking', 'Wandern'),
    MapEntry('Everything', 'Alles'),
    MapEntry('Bike', 'Rad'),
    MapEntry('Run', 'Lauf'),
    MapEntry('Cycle detail', 'Raddetail'),
    MapEntry('Cycle paths', 'Radwege'),
    MapEntry('Map stats', 'Kartenstatistiken'),
    MapEntry('Save PNG', 'PNG speichern'),
    MapEntry(
      'Export route summary and splits to PNG.',
      'Zusammenfassung, Route und Splits als PNG exportieren.',
    ),
    MapEntry('Open overlay', 'Overlay offnen'),
    MapEntry(
      'Share overlay was cancelled.',
      'Das Teilen des Overlays wurde abgebrochen.',
    ),
    MapEntry('Sharing overlay failed', 'Teilen des Overlays fehlgeschlagen'),
    MapEntry('Level', 'Level'),
    MapEntry('phase', 'Phase'),
    MapEntry('active zones', 'aktive Zonen'),
    MapEntry('remaining to target', 'bis zum Ziel verbleibend'),
    MapEntry('goal', 'Ziel'),
    MapEntry('left today', 'heute ubrige'),
    MapEntry('claimed', 'eingelost'),
    MapEntry('earned', 'verdient'),
    MapEntry('reward', 'Belohnung'),
    MapEntry('rewards', 'Belohnungen'),
    MapEntry('Support', 'Support'),
    MapEntry('Revenue support', 'Umsatzunterstutzung'),
    MapEntry('Player reward', 'Spielerbelohnung'),
    MapEntry('XP boost', 'XP-Boost'),
    MapEntry('Daily cap reached', 'Tagliches Limit erreicht'),
    MapEntry('Watch rewarded ad', 'Belohnte Werbung ansehen'),
    MapEntry('Preparing ad...', 'Werbung wird vorbereitet...'),
    MapEntry('Ready to launch', 'Bereit zum Start'),
    MapEntry('Stand by', 'Bitte warten'),
    MapEntry('Limit reached', 'Limit erreicht'),
    MapEntry('Reset soon', 'Reset bald'),
    MapEntry('Golden claim', 'Goldene Belohnung'),
    MapEntry('Daily completion', 'Tagesabschluss'),
    MapEntry('Next reward', 'Nachste Belohnung'),
    MapEntry('Claimed today', 'Heute eingelost'),
    MapEntry('Left today', 'Heute ubrige'),
    MapEntry('Reset in', 'Reset in'),
    MapEntry('Watch ad', 'Werbung ansehen'),
    MapEntry('Challenge Wall', 'Challenge-Wand'),
    MapEntry('Campaigns', 'Kampagnen'),
    MapEntry('Campaign Feed', 'Kampagnen-Feed'),
    MapEntry('Chronicle', 'Chronik'),
    MapEntry('Districts', 'Distrikte'),
    MapEntry('Exhibits', 'Exponate'),
    MapEntry('Museum', 'Museum'),
    MapEntry('Laboratory', 'Labor'),
    MapEntry('Runner Shop', 'Laufershop'),
    MapEntry('Upgrade Lab', 'Upgrade-Labor'),
    MapEntry('Stadium Gate', 'Stadiontor'),
    MapEntry('Current zone', 'Aktuelle Zone'),
    MapEntry('Campus time', 'Campus-Zeit'),
    MapEntry('Runner state', 'Lauferstatus'),
    MapEntry('Current streak', 'Aktuelle Serie'),
    MapEntry('Daily reward ladder', 'Tagliche Belohnungsleiter'),
    MapEntry('Free XP', 'Freie XP'),
    MapEntry('Latest first', 'Neueste zuerst'),
    MapEntry('Featured first', 'Empfohlene zuerst'),
    MapEntry('Latest', 'Neueste'),
    MapEntry('Overview', 'Uberblick'),
    MapEntry('Challenges', 'Challenges'),
    MapEntry('Rankings', 'Rankings'),
    MapEntry('Game', 'Spiel'),
    MapEntry('Leaderboard', 'Bestenliste'),
    MapEntry('Top 200 by level', 'Top 200 nach Level'),
    MapEntry('Around your current position', 'Um deine aktuelle Position'),
    MapEntry('Waiting for live players', 'Warten auf Live-Spieler'),
    MapEntry('Live ladder', 'Live-Leiter'),
    MapEntry(
      'Local ladder (waiting for server)',
      'Lokale Leiter (wartet auf Server)',
    ),
    MapEntry('You', 'Du'),
    MapEntry('Focus Event', 'Fokusdisziplin'),
    MapEntry('Focus event', 'Fokusdisziplin'),
    MapEntry('Readiness', 'Bereitschaft'),
    MapEntry('Load', 'Belastung'),
    MapEntry('Coach picks', 'Coach-Auswahl'),
    MapEntry(
      'Swipe through the workouts the coach thinks matter most right now.',
      'Wische durch die Workouts, die der Coach gerade am wichtigsten findet.',
    ),
    MapEntry('Easier', 'Leichter'),
    MapEntry('Low stress', 'Niedriger Stress'),
    MapEntry('Balanced', 'Ausgewogen'),
    MapEntry('Best fit', 'Bester Fit'),
    MapEntry('Challenge', 'Herausforderung'),
    MapEntry('Harder', 'Harter'),
    MapEntry('Variety', 'Abwechslung'),
    MapEntry('Fresh stimulus', 'Neuer Reiz'),
    MapEntry(
      'Cleaner recovery options without losing momentum.',
      'Klarere Erholungsoptionen ohne Momentum zu verlieren.',
    ),
    MapEntry(
      'Sessions near your current normal load and rhythm.',
      'Einheiten nahe an deiner aktuellen normalen Belastung und deinem Rhythmus.',
    ),
    MapEntry(
      'Bigger stimulus only when the week can absorb it.',
      'Grosserer Reiz nur, wenn die Woche ihn aufnehmen kann.',
    ),
    MapEntry(
      'New movement patterns that support running durability.',
      'Neue Bewegungsmuster, die deine Laufrobustheit unterstutzen.',
    ),
    MapEntry('picks', 'Auswahlen'),
    MapEntry('Sharpen readiness', 'Bereitschaft scharfen'),
    MapEntry('Send to calendar', 'In Kalender senden'),
    MapEntry('Fans', 'Fans'),
    MapEntry('Prestige', 'Prestige'),
    MapEntry('Energy', 'Energie'),
    MapEntry('Form', 'Form'),
    MapEntry('Morale', 'Moral'),
    MapEntry('Settings', 'Einstellungen'),
    MapEntry('Athletics', 'Athletik'),
    MapEntry('Profile', 'Profil'),
    MapEntry('Training', 'Training'),
    MapEntry('Nutrition', 'Ernahrung'),
    MapEntry('Game mode', 'Spielmodus'),
    MapEntry('Main', 'Start'),
    MapEntry('Account', 'Konto'),
    MapEntry('ACCOUNT', 'KONTO'),
    MapEntry('Connected Apps', 'Verbundene Apps'),
    MapEntry('CONNECTED APPS', 'VERBUNDENE APPS'),
    MapEntry('About', 'Info'),
    MapEntry('ABOUT', 'INFO'),
    MapEntry('General', 'Allgemein'),
    MapEntry('GENERAL', 'ALLGEMEIN'),
    MapEntry('Language', 'Sprache'),
    MapEntry('Privacy Policy', 'Datenschutz'),
    MapEntry('Terms of Service', 'Nutzungsbedingungen'),
    MapEntry('Version', 'Version'),
    MapEntry('Connected', 'Verbunden'),
    MapEntry('Disconnected', 'Getrennt'),
    MapEntry('Connect', 'Verbinden'),
    MapEntry('Disconnect', 'Trennen'),
    MapEntry('Google account', 'Google-Konto'),
    MapEntry('Google Sign-In', 'Google-Anmeldung'),
    MapEntry('Google', 'Google'),
    MapEntry('Strava', 'Strava'),
    MapEntry('Backup', 'Backup'),
    MapEntry('Diagnostics', 'Diagnose'),
    MapEntry('Restore', 'Wiederherstellen'),
    MapEntry('Cloud', 'Cloud'),
    MapEntry('Local', 'Lokal'),
    MapEntry('sync', 'Synchronisierung'),
    MapEntry('Sync', 'Synchronisierung'),
    MapEntry('Refresh', 'Aktualisieren'),
    MapEntry('Refreshing', 'Aktualisierung'),
    MapEntry('Loading', 'Laden'),
    MapEntry('loading', 'laden'),
    MapEntry('Error', 'Fehler'),
    MapEntry('error', 'fehler'),
    MapEntry('failed', 'fehlgeschlagen'),
    MapEntry('Failed', 'Fehlgeschlagen'),
    MapEntry('saved', 'gespeichert'),
    MapEntry('Saved', 'Gespeichert'),
    MapEntry('Delete', 'Loschen'),
    MapEntry('Remove', 'Entfernen'),
    MapEntry('Edit', 'Bearbeiten'),
    MapEntry('Update', 'Aktualisieren'),
    MapEntry('Add', 'Hinzufugen'),
    MapEntry('Create', 'Erstellen'),
    MapEntry('Save', 'Speichern'),
    MapEntry('Cancel', 'Abbrechen'),
    MapEntry('Close', 'Schliessen'),
    MapEntry('Open', 'Offnen'),
    MapEntry('Done', 'Fertig'),
    MapEntry('Search', 'Suchen'),
    MapEntry('Filter', 'Filter'),
    MapEntry('Filters', 'Filter'),
    MapEntry('Clear', 'Zurucksetzen'),
    MapEntry('Overview', 'Uberblick'),
    MapEntry('Summary', 'Zusammenfassung'),
    MapEntry('Details', 'Details'),
    MapEntry('Status', 'Status'),
    MapEntry('Today', 'Heute'),
    MapEntry('Week', 'Woche'),
    MapEntry('Month', 'Monat'),
    MapEntry('Year', 'Jahr'),
    MapEntry('Day', 'Tag'),
    MapEntry('days', 'Tage'),
    MapEntry('day', 'Tag'),
    MapEntry('hours', 'Stunden'),
    MapEntry('hour', 'Stunde'),
    MapEntry('minutes', 'Minuten'),
    MapEntry('minute', 'Minute'),
    MapEntry('Activity', 'Aktivitat'),
    MapEntry('activity', 'aktivitat'),
    MapEntry('Activities', 'Aktivitaten'),
    MapEntry('activities', 'Aktivitaten'),
    MapEntry('Workout', 'Workout'),
    MapEntry('Session', 'Einheit'),
    MapEntry('session', 'Einheit'),
    MapEntry('sessions', 'Einheiten'),
    MapEntry('Distance', 'Distanz'),
    MapEntry('Duration', 'Dauer'),
    MapEntry('Pace', 'Tempo'),
    MapEntry('Power', 'Leistung'),
    MapEntry('Speed', 'Geschwindigkeit'),
    MapEntry('Heart Rate', 'Herzfrequenz'),
    MapEntry('Calories', 'Kalorien'),
    MapEntry('Protein', 'Protein'),
    MapEntry('Carbohydrates', 'Kohlenhydrate'),
    MapEntry('Carbs', 'Kohlenhydrate'),
    MapEntry('Fat', 'Fett'),
    MapEntry('Hydration', 'Hydration'),
    MapEntry('Water', 'Wasser'),
    MapEntry('Meal', 'Mahlzeit'),
    MapEntry('Meals', 'Mahlzeiten'),
    MapEntry('Fitness Cookbook', 'Fitness-Kochbuch'),
    MapEntry('Breakfast', 'Frühstück'),
    MapEntry('Snack', 'Snack'),
    MapEntry('Lunch', 'Mittagessen'),
    MapEntry('Dinner', 'Abendessen'),
    MapEntry('Dessert / Buchta', 'Dessert / Kuchen'),
    MapEntry('Pre-workout', 'Vor dem Training'),
    MapEntry('Post-workout', 'Nach dem Training'),
    MapEntry('All', 'Alle'),
    MapEntry('All types', 'Alle Typen'),
    MapEntry('High protein', 'Proteinreich'),
    MapEntry('Quick', 'Schnell'),
    MapEntry('Meal prep', 'Meal Prep'),
    MapEntry('Lean', 'Leicht'),
    MapEntry('Vegetarian', 'Vegetarisch'),
    MapEntry('Sweet', 'Süß'),
    MapEntry('Recovery', 'Regeneration'),
    MapEntry('Comfort', 'Comfort'),
    MapEntry('Any time', 'Jederzeit'),
    MapEntry('Goal', 'Ziel'),
    MapEntry('Time', 'Zeit'),
    MapEntry(
      'Build meals that are actually good.',
      'Stell Mahlzeiten zusammen, die wirklich gut sind.',
    ),
    MapEntry(
      'Pick breakfast, snack, lunch, dinner, dessert or workout meals, narrow it down by goal and time, then save 1 serving straight to Library.',
      'Wähle Frühstück, Snack, Mittagessen, Abendessen, Dessert oder Workout-Mahlzeiten, filtere nach Ziel und Zeit und speichere 1 Portion direkt in der Library.',
    ),
    MapEntry(
      'Search chicken, oats, sweet, pasta...',
      'Suche nach chicken, oats, sweet, pasta...',
    ),
    MapEntry(
      'No recipes match this filter yet. Try a different category, a softer goal filter or a shorter search.',
      'Noch passt kein Rezept zu diesem Filter. Probiere eine andere Kategorie, ein weicheres Ziel oder eine kürzere Suche.',
    ),
    MapEntry('Saved', 'Gespeichert'),
    MapEntry('Save 1 serving', '1 Portion speichern'),
    MapEntry('Eat now', 'Jetzt essen'),
    MapEntry(
      'was saved to Library as 1 serving.',
      'wurde als 1 Portion in der Library gespeichert.',
    ),
    MapEntry('Library connection', 'Library-Verbindung'),
    MapEntry(
      'This recipe is already stored in Library as 1 serving. From there the user can log it straight into the day.',
      'Dieses Rezept ist bereits als 1 Portion in der Library gespeichert. Von dort kann es direkt in den Tag eingetragen werden.',
    ),
    MapEntry(
      'Save 1 serving to Library and it becomes a quick-log meal with all nutrition values pre-filled.',
      'Speichere 1 Portion in der Library und sie wird zu einer Quick-Log-Mahlzeit mit vorausgefüllten Nährwerten.',
    ),
    MapEntry('Already in Library', 'Bereits in der Library'),
    MapEntry('Nutrition', 'Nährwerte'),
    MapEntry('Per serving', 'Pro Portion'),
    MapEntry('Whole recipe', 'Ganzes Rezept'),
    MapEntry('Serving size', 'Portionsgröße'),
    MapEntry('Recipe weight', 'Rezeptgewicht'),
    MapEntry('Portions', 'Portionen'),
    MapEntry('Ingredients', 'Zutaten'),
    MapEntry('Procedure', 'Zubereitung'),
    MapEntry('Why this works', 'Warum das funktioniert'),
    MapEntry('items', 'Einträge'),
    MapEntry('servings', 'Portionen'),
    MapEntry('serving', 'Portion'),
    MapEntry('portion', 'Portion'),
    MapEntry('protein', 'Protein'),
    MapEntry('carbs', 'Kohlenhydrate'),
    MapEntry('fat', 'Fett'),
    MapEntry('Divide into', 'Teile in'),
    MapEntry(', about ', ', jeweils etwa '),
    MapEntry('each.', 'pro Stück.'),
    MapEntry('Food', 'Lebensmittel'),
    MapEntry('Drink', 'Getrank'),
    MapEntry('Supplement', 'Supplement'),
    MapEntry('Routine', 'Routine'),
    MapEntry('Target', 'Ziel'),
    MapEntry('Goal', 'Ziel'),
    MapEntry('Goals', 'Ziele'),
    MapEntry('Plan', 'Plan'),
    MapEntry('Roadmap', 'Roadmap'),
    MapEntry('Coach', 'Coach'),
    MapEntry('Review', 'Review'),
    MapEntry('Notes', 'Notizen'),
    MapEntry('Note', 'Notiz'),
    MapEntry('Record', 'Rekord'),
    MapEntry('Records', 'Rekorde'),
    MapEntry('Badge', 'Abzeichen'),
    MapEntry('Badges', 'Abzeichen'),
    MapEntry('Equipment', 'Ausrustung'),
    MapEntry('Zone', 'Zone'),
    MapEntry('Zones', 'Zonen'),
    MapEntry('News', 'News'),
    MapEntry('Athletes', 'Athleten'),
    MapEntry('Athlete', 'Athlet'),
    MapEntry('Women', 'Frauen'),
    MapEntry('Men', 'Manner'),
    MapEntry('Ready', 'Bereit'),
    MapEntry('completed', 'abgeschlossen'),
    MapEntry('Completed', 'Abgeschlossen'),
    MapEntry('planned', 'geplant'),
    MapEntry('Planned', 'Geplant'),
    MapEntry('No data found', 'Keine Daten gefunden'),
    MapEntry('Try Refreshing', 'Erneut aktualisieren'),
    MapEntry('Customize', 'Anpassen'),
    MapEntry('Edit card details', 'Kartendetails bearbeiten'),
    MapEntry('Platform / Layout', 'Layout / Plattform'),
    MapEntry('Accent Color', 'Akzentfarbe'),
    MapEntry('Headline / Title', 'Kartenüberschrift'),
    MapEntry('Narrative / Body', 'Karteninhalt'),
    MapEntry('Next Action', 'Nächster Schritt'),
    MapEntry('Save changes', 'Änderungen speichern'),
    MapEntry('Share customized PNG', 'Angepasstes PNG teilen'),
  ];

  static const Map<String, String> _englishSourceOverrides = <String, String>{
    'Dnes': 'Today',
    'Trénink': 'Training',
    'Výživa': 'Nutrition',
    'Hra': 'Game',
    'Profil': 'Profile',
    'Nastavení': 'Settings',
    'Připojeno': 'Connected',
    'Odpojeno': 'Disconnected',
    'Aktivní': 'Active',
    'Připojit': 'Connect',
    'Odpojit': 'Disconnect',
    'Spravovat': 'Manage',
    'Aktivovat': 'Activate',
    'Obnovit': 'Restore',
    'Bezplatná verze': 'Free Tier',
    'O aplikaci': 'About',
    'Osobní rekordy': 'Personal Bests',
    'Tepové zóny': 'Heart Rate Zones',
    'Vybavení a boty': 'Equipment & Shoes',
    'Nastavení & Integrace': 'Settings & Integrations',
    'Centrum regenerace a odpočinku': 'Recovery & Rest Center',
    'Tréninkový plánovač & Bloky': 'Training Planner & Blocks',
    'Vědecká laboratoř & Diagnostika': 'Scientific Lab & Diagnostics',
    'Command Deck (50+ modulů & OS)': 'Command Deck (50+ modules & OS)',
    'Senzory & Telemetrie dat': 'Sensors & Data Telemetry',
    'Připojené služby (Strava, Garmin)': 'Connected Services (Strava, Garmin)',
    'Předvolby & Nastavení aplikace': 'Preferences & App Settings',
    'Kondice a regenerace': 'Fitness & Recovery',
    'Připravenost': 'Readiness',
    'Optimální': 'Optimal',
    'Regenerace': 'Recovery',
    'Tréninky': 'Workouts',
    'Zaznamenáno': 'Recorded',
    'Aktivní boty': 'Active Shoes',
    'Sledováno': 'Tracked',
    'Klidový tep': 'Resting HR',
    'Základní hodnota': 'Baseline',
    'JAZYK A REGION': 'LANGUAGE & REGION',
    'PŘEDPLATNÉ & VIP ČLENSTVÍ': 'SUBSCRIPTION & VIP MEMBERSHIP',
    'REŽIM APLIKACE A SÍTĚ': 'APPLICATION & NETWORK MODE',
    'GRAFIKA A HAPTIKA (VÝKON MOBILU)': 'GRAPHICS & HAPTICS (PERFORMANCE)',
    'AI TRENÉR (COACH ENGINE)': 'AI COACH (COACH ENGINE)',
    'PŘIPOJENÉ SPORTOVNÍ SLUŽBY': 'CONNECTED FITNESS SERVICES',
    'CLOUD ZÁLOHA A ÚČET': 'CLOUD BACKUP & ACCOUNT',
    'PRŮVODCE A REGULACE': 'GUIDE & COMPLIANCE',
    'O APLIKACI': 'ABOUT',
    'Běh': 'Run',
    'Kolo': 'Bike',
    'Cyklo detail': 'Bike detail',
    'Cyklostezky': 'Cycle paths',
    'Export overlaye se nepovedl: \$e': 'Overlay export failed: \$e',
    'Export souhrnu, trasy a splitů do PNG.':
        'Export summary, route, and splits to PNG.',
    'Otevřít overlaye': 'Open overlays',
    'Počet sloupců': 'Column count',
    'Počítám hexy': 'Calculating hexes',
    'Sdílení overlaye bylo zrušeno.': 'Overlay sharing was cancelled.',
    'Sdílení overlaye se nepovedlo: \$e': 'Overlay sharing failed: \$e',
    'Sdílet': 'Share',
    'Sledovat mě': 'Track me',
    'Smyčky (\$_countClosedRoutes)': 'Loops (\$_countClosedRoutes)',
    'Statistiky mapy': 'Map stats',
    'Stáhnout overlaye': 'Download overlays',
    'Světlý text': 'Light text',
    'Sync do kalendáře': 'Sync to calendar',
    'Turistické': 'Hiking',
    'Uložit PNG': 'Save PNG',
    'Velikost písma': 'Font size',
    'Vše': 'Everything',
    'Území (\${_territory.filledAreas.length})':
        'Territory (\${_territory.filledAreas.length})',
    'Hexy (\${_territory.cells.length})': 'Hexes (\${_territory.cells.length})',
    '\$activeDays aktivních dnů': '\$activeDays active days',
    '\$sessionTarget plánovaných session slotů':
        '\$sessionTarget planned session slots',
    'Coach plánuje celý týden, ale po dokončených a odreviewovaných session umí přestavět i další dny.':
        'The coach plans the whole week, but after completed and reviewed sessions it can also rebuild the next days.',
  };
}
