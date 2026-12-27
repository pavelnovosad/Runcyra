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
      'Quick add': 'Rychle přidat',
      'Verification failed. Please try again.':
          'Ověření selhalo. Zkus to prosím znovu.',
      'Browse popular meals, filter them, save 1 serving to Library and log them fast.':
          'Procházej oblíbená jídla, filtruj je, ulož si 1 porci do Knihovny a zapisuj je rychle.',
      'Build a complete item from ingredients and exact amounts':
          'Sestav kompletní položku z ingrediencí a přesného množství',
      'No recent {category}s yet.': 'Zatím žádné nedávné položky ({category}).',
      'Searching food': 'Hledám jídlo',
      'Normal': 'Normální',
      'Illness': 'Nemoc',
      'Injury': 'Zranění',
      'Vacation': 'Dovolená',
      'Taper': 'Ladění (Taper)',
      'Standard progression toward your goal race.':
          'Standardní progrese podle cílového závodu.',
      'Disables intensity, prioritizes rest and safe return.':
          'Vypne intenzitu, nastaví klid a bezpečný návrat.',
      'Replaces impact runs with gentle recovery and mobility.':
          'Nahradí dopadové běhy šetrnou regenerací a mobilitou.',
      'Reduces volume by 30% to maintain fitness while traveling.':
          'Zkrátí objem o 30 % pro udržení kondice na cestách.',
      'Reduces volume by 25% while keeping short strides.':
          'Sníží objem o 25 % při zachování krátkých rovinek.',
      'Cycling cadence': 'Kadence na kole',
      'Cycling': 'Cyklistika',
      'Marathon': 'Maraton',
      'Duathlon': 'Duatlon',
      'Units': 'Jednotky',
      'Metric (km)': 'Metrické (km)',
      'Imperial (mi)': 'Imperiální (mi)',
      'Choose metric (km, min/km) or imperial (mi, min/mi) units.':
          'Vyber metrické (km, min/km) nebo imperiální (mi, min/mi) jednotky.',
      'Product name': 'Název produktu',
      'Calories (kcal)': 'Kalorie (kcal)',
      'Protein (g)': 'Bílkoviny (g)',
      'Carbs (g)': 'Sacharidy (g)',
      'Fat (g)': 'Tuky (g)',
      'Enter calories or macros before saving.':
          'Před uložením zadej kalorie nebo makra.',
      'Enter valid non-negative numbers.': 'Zadej platná nezáporná čísla.',
      'Save item': 'Uložit položku',
      'This barcode is not in the nutrition database yet. Enter its name and macros before saving.':
          'Tento čárový kód zatím není v databázi. Před uložením zadej název a makra.',
      'STARTER BUNDLE': 'STARTOVNÍ BALÍČEK',
      'One-time bundle': 'Jednorázový balíček',
      'Loading store prices...': 'Načítám ceny z obchodu...',
      'Failed to load chats': 'Chyba při načítání chatů',
      'Failed to load messages': 'Chyba při načítání zpráv',
      'Adjust based on current fatigue': 'Úprava podle aktuální únavy',
      'How should I adjust today’s run based on fatigue?':
          'Jak upravit dnešní běh podle únavy?',
      'Sleep & HRV': 'Spánek & HRV',
      'Morning readiness for training': 'Ranní připravenost na zátěž',
      'What do my HRV and sleep quality say?':
          'Co říká moje HRV a kvalita spánku?',
      'Race Pace': 'Závodní tempo',
      'Pacing and effort distribution': 'Pacing a rozložení sil',
      'Suggest an optimal pace for my next race':
          'Navrhni optimální tempo na příští závod',
      'AI TRAINING COACH': 'AI TRÉNINKOVÝ KOUČ',
      'Training Consultant': 'Tréninkový konzultant',
      'Physiology, training zones, and recovery in one place.':
          'Fyziologie, tréninkové zóny a regenerace na jednom místě.',
      'Give me a tough challenge for today!':
          'Dej mi pořádnou výzvu na dnešní den!',
      'What are my weak spots and what should I focus on?':
          'Jaké jsou moje slabé stránky a na co se zaměřit?',
      'What is my ACWR ratio and what does it mean?':
          'Jaký je můj poměr ACWR a co to znamená?',
      'Copied': 'Zkopírováno',
      'Copy': 'Kopírovat',
      'Beginner (0–15 km/week)': 'Začátečník (0–15 km/týden)',
      'Regular runner (15–45 km/week)': 'Pravidelný běžec (15–45 km/týden)',
      'Competitive racer (45+ km/week)': 'Výkonnostní závodník (45+ km/týden)',
      'Could not connect to Apple Health or GPS. You can enable it anytime in Settings.':
          'Připojení k Apple Health nebo GPS se nezdařilo. Můžeš ho povolit kdykoli v Nastavení.',
      'Skip': 'Přeskočit',
      'Preparing plan...': 'Připravuji plán...',
      'Enter app': 'Vstoupit do aplikace',
      'Continue': 'Pokračovat',
      'Running telemetry': 'Běžecká telemetrie',
      'of the next generation': 'nové generace',
      'Combining Garmin predictions, Whoop biometrics, and calm precision on every kilometer.':
          'Spojení predikcí Garminu, biometrie Whoop a klidné přesnosti na každém kilometru.',
      'Real-time physiologically adjusted pace based on the Minetti gradient model.':
          'Fyziologický přepočet tempa v reálném čase podle Minettiho modelu stoupání.',
      'Whoop Day Strain & Recovery': 'Whoop Day Strain & Regenerace',
      'Autonomous strain target (0–21) computed from heart rate variability (HRV).':
          'Autonomní zátěžový terč (0–21) počítaný z variability srdeční frekvence (HRV).',
      '5K, 10K, half marathon, and marathon race time predictions calibrated to your training.':
          'Predikce časů na 5K, 10K, půlmaraton a maraton kalibrované tvým tréninkem.',
      'PRIVACY & DATA': 'SOUKROMÍ & DATA',
      'Your data belongs only to you': 'Tvoje data patří jen tobě',
      'All routes, heart rate, and sleep telemetry stay exclusively in encrypted storage on your device.':
          'Všechny trasy, srdeční tep i spánková telemetrie zůstávají výhradně v šifrovaném úložišti na tvém zařízení.',
      'Encrypted local AES-256 storage': 'Šifrované lokální úložiště AES-256',
      'Routes and data are never sent to ad brokers.':
          'Trasy a data nejsou odesílána reklamním zprostředkovatelům.',
      'Automatic Apple Health import': 'Automatický import z Apple Health',
      'Resting heart rate, sleep debt, and morning HRV for recovery calculations.':
          'Klidový tep, spánkový dluh a ranní HRV pro výpočet regenerace.',
      'Background GPS recording': 'GPS záznam na pozadí',
      'Accurate pace and kilometer split tracking even while the screen is locked.':
          'Přesné sledování tempa a kilometrových splitů i při zamčené obrazovce.',
      'Apple Health connected': 'Apple Health propojeno',
      'Connecting...': 'Propojuji...',
      'Enable Apple Health & GPS': 'Povolit Apple Health & GPS',
      'PHYSIOLOGICAL CALIBRATION': 'FYZIOLOGICKÁ KALIBRACE',
      'Profile calibration': 'Přizpůsobení profilu',
      'Algorithms tailor race time estimates and strain zones to your current fitness.':
          'Algoritmy přizpůsobí odhad závodních časů a zóny zátěže tvým možnostem.',
      'RUNNING EXPERIENCE': 'BĚŽECKÁ ZKUŠENOST',
      'MAIN GOAL / RACE': 'HLAVNÍ CÍL / ZÁVOD',
      'Fitness & speed': 'Kondice & rychlost',
      'WEEKLY TARGET VOLUME': 'TÝDENNÍ CÍLOVÝ OBJEM',
      ' km / week': ' km / týden',
      'STATUS: READY': 'STATUS: PŘIPRAVENO',
      'Everything is ready': 'Vše je připraveno',
      'Lace up, grab your headphones, and run. Your 8-week starter plan, map, and predictions are ready for the first kilometer.':
          'Obuj boty, připrav sluchátka a vyběhni. Tvůj 8týdenní startovní plán, mapa a predikce jsou nachystané na první kilometr.',
      'WEEKLY GOAL': 'TÝDENNÍ CÍL',
      '{km} km / week': '{km} km / týden',
      'STARTER PLAN': 'STARTOVNÍ PLÁN',
      '8 weeks • {goal}': '8 týdnů • {goal}',
      'Apple Health & WidgetKit active': 'Apple Health & WidgetKit aktivní',
      'WidgetKit & Live Activities active':
          'WidgetKit & Live Activities aktivní',
      'Add the RunCyra widget to your Lock Screen and Home Screen.':
          'Přidej si widget RunCyra na zamčenou i domovskou obrazovku.',
      'Unlock full AI pace analysis, satellite maps, and ad-free 9:16 stickers.':
          'Odemkni plnou AI analýzu tempa, satelitní mapy a 9:16 samolepky bez reklam.',
      'View Runcyra Pro plans': 'Zobrazit plány Runcyra Pro',
      'No target race': 'Bez cílového závodu',
      'Athletics': 'Atletika',
      'Training': 'Trénink',
      'Nutrition': 'Výživa',
      'Game': 'Hra',
      'Hra': 'Hra',
      // rankings_screen calls 'Game Mode' with a capital M; without this exact
      // key the lookup misses and substring replacement renders 'Hra Mode'.
      'Profile': 'Profil',
      'Settings': 'Nastavení',
      'Language': 'Jazyk',
      'ABOUT': 'O APLIKACI',
      'Active': 'Aktivní',
      'Manage': 'Spravovat',
      'Activate': 'Aktivovat',
      'Restore': 'Obnovit',
      'Free Tier': 'Bezplatná verze',
      'Personal Bests': 'Osobní rekordy',
      'Heart Rate Zones': 'Tepové zóny',
      'Equipment & Shoes': 'Vybavení a boty',
      'Settings & Integrations': 'Nastavení & Integrace',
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
      'GUIDE & COMPLIANCE': 'PRŮVODCE A REGULACE',
      'Language change applies immediately across the app and training plan.':
          'Změna jazyka se okamžitě projeví v celé aplikaci a tréninkovém plánu.',
      'You can change or cancel your subscription anytime in your Apple ID settings.':
          'Předplatné můžete kdykoli změnit nebo zrušit v nastavení svého účtu Apple ID.',
      'You can change or cancel your subscription anytime in your Google Play account settings.':
          'Předplatné můžete kdykoli změnit nebo zrušit v nastavení vašeho účtu Google Play.',
      'Subscription unlocks full biomechanics, 3D stadium, and unlimited AI coach.':
          'Předplatné odemkne kompletní biomechaniku, 3D stadion a neomezeného AI trenéra.',
      'Full Offline Mode': 'Kompletní Offline Režim',
      'Verify device again': 'Znovu ověřit zařízení',
      'Your session expired. Verify your identity to unlock.':
          'Vaše relace vypršela. Ověřte svoji identitu pro odemčení.',
      'Sign-out failed. Check your connection and try again.':
          'Odhlášení se nezdařilo. Zkontrolujte připojení a zkuste to znovu.',
      'Too many failed attempts. Try again in {seconds} s.':
          'Příliš mnoho neúspěšných pokusů. Zkuste to znovu za {seconds} s.',
      'Locked ({seconds} s)': 'Zamčeno ({seconds} s)',
      'Unlock app': 'Odemknout aplikaci',
      'Show password': 'Zobrazit heslo',
      'Hide password': 'Skrýt heslo',
      'Clear text': 'Vymazat text',
      'athlete profile updated': 'profil sportovce aktualizován',
      'Set your athlete profile, realistic capacity, and exact weekly windows so the coach can build a tailored plan automatically.':
          'Nastav sportovce, reálnou kapacitu a přesná okna v týdnu. Coach pak z toho postaví smysluplný plán bez zbytečné ruční práce.',
      'First tell the coach who you are, how much you can handle, and when you can actually train. The rest is calculated for you.':
          'Nejdřív řekni coachi kdo jsi, kolik zvládneš a kdy opravdu můžeš trénovat. Zbytek dopočítá za tebe.',
      '{count} active days': '{count} aktivních dnů',
      'Pick only the essentials. The coach will derive the right planning style from them.':
          'Vyber jen to podstatné. Coach z toho odvodí správný styl plánování.',
      'Running is the main focus of the plan': 'Běh je hlavní osa plánu',
      'Cycling is the main focus of the plan': 'Kolo je hlavní osa plánu',
      'Combination of running and cycling': 'Kombinace běhu a kola',
      'Check only what is truly a priority right now. The coach will adapt workout types accordingly.':
          'Zaklikni jen to, co má být teď opravdu prioritní. Coach tomu přizpůsobí typy tréninků.',
      'Reality matters most here. The more accurate your input, the better your sessions.':
          'Tady je nejdůležitější realita. Čím přesněji to nastavíš, tím lepší budou session.',
      'Set to 0 if you do not want to plan running right now.':
          'Dej 0, pokud teď běh nechceš vůbec plánovat.',
      'Set to 0 if you do not want cycling in your plan.':
          'Dej 0, pokud plán nechceš stavět na kole.',
      'What you can safely handle right now.': 'Co teď bezpečně uneseš.',
      'Current safe long ride distance.': 'Aktuální bezpečná dlouhá jízda.',
      'Select only realistic windows. Each selected window is one specific coach session slot.':
          'Zaklikej jen reálná okna. Každé vybrané okno je jeden konkrétní coach session slot.',
      '{count} planned session slots': '{count} plánovaných session slotů',
      'The coach fills every selected slot with a specific workout for that part of the day.':
          'Coach vyplní každý vybraný slot konkrétním tréninkem pro tu část dne.',
      'Configure the factors that most affect safety and quality in the final days before your goal.':
          'Tady nastavíš věci, které nejvíc mění bezpečnost a kvalitu posledních dnů před cílem.',
      'The coach will be more conservative with progression, doubles, and workout substitutions.':
          'Coach bude opatrnější s progresí, doubles i náhradami tréninků.',
      'No race day set yet.': 'Zatím není nastavený den závodu.',
      'The coach uses this to dial in your taper, final pre-race days, warm-up, and race-day script.':
          'Coach podle toho doladí taper, poslední dny před závodem i přesný warm-up a race-day script.',
      'Plan a route with AI or explore the territory map.':
          'Naplánuj si trasu s umělou inteligencí nebo se podívej na mapu dobytí.',
      'Once generated, the coach schedules today and the next 6 days based on your slots, goal, and activity history.':
          'Po vygenerování coach rozepíše dnešek i dalších 6 dnů přesně podle zadaných slotů, cíle a historických aktivit.',
      'Easy run': 'Lehký běh',
      'Recovery run': 'Regenerační běh',
      'Tempo run': 'Tempový běh',
      'Long run': 'Dlouhý běh',
      'Interval training': 'Intervalový trénink',
      'Strength training': 'Silový trénink',
      'Endurance ride': 'Vytrvalostní jízda',
      'Z1–Z2 · Easy endurance': 'Z1–Z2 · Lehká vytrvalost',
      'Easy endurance': 'Lehká vytrvalost',
      'Moderate aerobic': 'Střední aerobní',
      'Threshold pace': 'Prahové tempo',
      'High intensity': 'Vysoká intenzita',
      'Recovery phase': 'Obnovná fáze',
      'Base phase': 'Základní fáze',
      'Build phase': 'Rozvojová fáze',
      'Peak phase': 'Vrcholná fáze',
      'Taper phase': 'Ladění formy',
      'Race phase': 'Závodní fáze',
      'Transition phase': 'Přechodná fáze',
      'Running': 'Běh',
      'Run + Bike': 'Běh + kolo',
      'First 5K': 'Prvních 5 km',
      'Faster 5K': 'Rychlejších 5 km',
      'Faster 10K': 'Rychlejších 10 km',
      'Half marathon': 'Půlmaraton',
      'Ultra distance': 'Ultra vzdálenost',
      'Cycling base': 'Cyklistický základ',
      'Climbing block': 'Vrchařský blok',
      'Return to sport': 'Návrat ke sportu',
      'Conservative': 'Konzervativní',
      'Polarized': 'Polarizovaný',
      'Pyramidal': 'Pyramidový',
      'Threshold': 'Prahový',
      'ACTIVITY': 'AKTIVITA',
      'Add Session Manually': 'Přidat trénink ručně',
      'Alert when running ahead or behind target pace':
          'Upozorní, když běžíš rychleji nebo pomaleji než cílové tempo',
      'Announce split time and pace delta each km':
          'Oznámí mezičas a odchylku tempa každý kilometr',
      'Apple account connected. Please complete your profile to continue.':
          'Účet Apple propojen. Vyplňte prosím profil pro pokračování.',
      'Athlete name': 'Jméno atleta',
      'Choose the app language': 'Vyber jazyk aplikace',
      'Choose your preferred language': 'Vyber preferovaný jazyk',
      'Clear route': 'Vymazat trasu',
      'Day': 'Den',
      'Delete Training Session?': 'Smazat trénink?',
      'Discipline': 'Disciplína',
      'Easy recovery run Z1': 'Lehký regenerační běh Z1',
      'Edit Session': 'Upravit trénink',
      'Follow App Language': 'Podle jazyka aplikace',
      'Garmin sync failed: {error}': 'Synchronizace Garminu selhala: {error}',
      'Garmin synced: {count} activities':
          'Garmin synchronizován: {count} aktivit',
      'Google account connected. Please complete your profile to continue.':
          'Účet Google propojen. Vyplňte prosím profil pro pokračování.',
      'Import File (GPX, FIT, TCX)': 'Importovat soubor (GPX, FIT, TCX)',
      'Intake Calculator': 'Kalkulačka příjmu',
      'Kilometer Split Cues': 'Hlášení po kilometrech',
      'LIVE VOICE COACH': 'ŽIVÝ HLASOVÝ TRENÉR',
      'Last synced {time}': 'Naposledy synchronizováno {time}',
      'Location (optional)': 'Lokalita (volitelné)',
      'Maps and loops for today\'s run': 'Mapy a okruhy pro dnešní běh',
      'Month': 'Měsíc',
      'Name': 'Jméno',
      'Not synced yet': 'Zatím nesynchronizováno',
      'Pace Correction Cues': 'Hlášení korekce tempa',
      'Post-Session Story': 'Příběh po tréninku',
      'Record Live GPS Activity': 'Zaznamenat živou GPS aktivitu',
      'Select a voice language or follow app language':
          'Vyber jazyk hlasu nebo následuj jazyk aplikace',
      'Share Story': 'Sdílet příběh',
      'Speak pacing and interval cues during workouts':
          'Hlásí tempo a intervaly během tréninků',
      'Sports Intelligence Reports': 'Sportovní analytické reporty',
      'Steady endurance run Z2': 'Vytrvalostní běh Z2',
      'Strava authorization': 'Strava autorizace',
      'Strava sync failed: {error}': 'Synchronizace Stravy selhala: {error}',
      'Streaks & Meaning': 'Série a význam',
      'Syncing': 'Synchronizace',
      'Syncing Apple Watch': 'Synchronizuji Apple Watch',
      'TTS voice and spoken coaching cues': 'TTS hlas a mluvené pokyny trenéra',
      'Tempo run Z3–Z4': 'Tempový běh Z3–Z4',
      'Test': 'Test',
      'Today\'s workout saved as an easy recovery jog.':
          'Dnešní trénink uložen jako lehký regenerační klus.',
      'Unable to start recording.': 'Nelze spustit záznam.',
      'Updating Garmin connection': 'Aktualizuji připojení Garmin',
      'Updating Health connection': 'Aktualizuji připojení Zdraví',
      'Updating Strava connection': 'Aktualizuji připojení Strava',
      'Voice Coach': 'Hlasový trenér',
      'Voice Coach Language': 'Jazyk hlasového trenéra',
      'Week': 'Týden',
      'Workout Details': 'Detail tréninku',
      '{service} sync failed: {error}':
          'Synchronizace {service} selhala: {error}',
      '{service} synced': '{service} synchronizováno',
      'Reduce motion': 'Omezit pohyb',
      'Minimize animations and blinking indicators across the app':
          'Minimalizuje animace a blikající indikátory v celé aplikaci',
      'Pause live updates': 'Pozastavit živé aktualizace',
      'Pause auto-refreshing feeds and live telemetry timers':
          'Pozastaví automaticky obnovované přehledy a živé časovače telemetrie',
      'Pause auto-refresh': 'Pozastavit automatické obnovování',
      'Resume auto-refresh': 'Obnovit automatické obnovování',
      'Zoom in': 'Přiblížit',
      'Zoom out': 'Oddálit',
      'Add friend': 'Přidat přítele',
      'Scan athlete QR code': 'Naskenovat QR kód atleta',
      'Back to today': 'Zpět na dnešek',
      'Territory details': 'Detail teritoria',
      'Breathing massage stroke': 'Dechový masážní tah',
      'Toggle flashlight': 'Přepnout svítilnu',
      'Customize widgets': 'Upravit widgety',
      'Sync queue': 'Fronta synchronizace',
      'All changes synced': 'Všechny změny synchronizovány',
      'Cloud & Online Mode': 'Cloud a online režim',
      'Development Online Mode': 'Vývojový Online Režim',
      'Stand-alone mobile operation without cloud':
          'Stand-alone mobilní provoz bez cloudu',
      'Online cloud sync enabled': 'Online cloudová synchronizace aktivní',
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
      'Automatic run sync': 'Automatická synchronizace běhů',
      'Activities, heart rate, and sleep':
          'Aktivity, tepová frekvence a spánek',
      'App version': 'Verze aplikace',
      'Privacy & Data (GDPR)': 'Soukromí & Data (GDPR)',
      'Garmin Connect Authorization': 'Autorizace Garmin Connect',
      '1. Click "Authorize" in the opened Garmin window.':
          '1. Klikněte na "Povolit" (Authorize) na otevřené stránce Garmin.',
      '2. Wait for redirect back to the app.':
          '2. Počkejte na přesměrování zpět do aplikace.',
      '3. Connection will complete automatically.':
          '3. Připojení se dokončí automaticky.',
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
      'Not set': 'Nenastaveno',
      'Connected': 'Připojeno',
      'Disconnected': 'Odpojeno',
      'Sign out': 'Odhlásit se',
      'Refreshing...': 'Obnovuji...',
      'Refresh': 'Obnovit',
      'Refreshed': 'Obnoveno',
      'Technical view': 'Technické zobrazení',
      'Exercise category filter': 'Filtr kategorie cviků',
      'Refresh diagnostics': 'Obnovit diagnostiku',
      'Connect': 'Připojit',
      'Disconnected from Strava': 'Strava byla odpojena',
      'Failed to connect to Strava': 'Připojení ke Stravě se nezdařilo',
      'Běh': 'Běh',
      'Kolo': 'Kolo',
      'Sdílet': 'Sdílet',
      'Uložit PNG': 'Uložit PNG',
      'Vše': 'Vše',
      'Privacy Policy': 'Zásady ochrany soukromí',
      'Terms of Service': 'Podmínky použití',
      'OK': 'OK',
      'Disconnect Strava?': 'Odpojit Stravu?',
      'This will stop syncing activities from Strava. Your existing synced activities will remain in the app.':
          'Toto zastaví synchronizaci aktivit ze Stravy. Již synchronizované aktivity v aplikaci zůstanou.',
      'Cancel': 'Zrušit',
      'Disconnect': 'Odpojit',
      'Could not launch URL': 'URL se nepodařilo otevřít',
      'Strava': 'Strava',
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
      'Fuel': 'Výživa',
      'Recovery': 'Regenerace',
      'AI Coach Chat': 'AI Trenér Chat',
      'Coach Persona': 'Osobnost kouče',
      'Listening...': 'Naslouchám...',
      'Playing Coach Voice...': 'Přehrávám hlas kouče...',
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
      'Perfect Exchange!': 'Dokonalá předávka!',
      'Good Exchange': 'Dobrá předávka',
      'Poor Exchange': 'Slabá předávka',
      'Baton Dropped!': 'Kolík upuštěn!',
      'Disqualified!': 'Diskvalifikace!',
      'Dismiss': 'Zavřít',
      'Rival Teams': 'Soupeřící týmy',
      'Exchanges': 'Předávky',
      'Baton pass minigame': 'Minihra s předáváním kolíku',
      'Combined Events': 'Víceboje',
      'Decathlon': 'Desetiboj',
      'Heptathlon': 'Sedmiboj',
      'Start Combined Event': 'Spustit víceboj',
      'Rivals': 'Soupeři',
      'Current Event': 'Aktuální disciplína',
      'Standings': 'Pořadí',
      'Diamond League': 'Diamantová liga',
      'Foul!': 'Přešlap!',
      'Perfect Attempt!': 'Dokonalý pokus!',
      'Good Attempt': 'Dobrý pokus',
      'Poor Attempt': 'Slabý pokus',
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
      'Card Theme': 'Vzhled karty',
      'Classic': 'Klasický',
      'Cyberpunk': 'Cyberpunk',
      'Dark Neon': 'Temný neon',
      'Minimalist': 'Minimalistický',
      'Shoe rotation stats': 'Statistiky rotace bot',
      // Icon-only controls carry their label as a tooltip, and that tooltip
      // is what a screen reader announces. Without these entries every one
      // of them stays English.
      'Back': 'Zpět',
      'Forward': 'Vpřed',
      'Send': 'Odeslat',
      'Notifications': 'Oznámení',
      'Play voice message': 'Přehrát hlasovou zprávu',
      'Stop voice playback': 'Zastavit přehrávání hlasu',
      'Pause': 'Pozastavit',
      'Enter fullscreen': 'Na celou obrazovku',
      'Collapse': 'Sbalit',
      'Expand': 'Rozbalit',
      'Bookmark': 'Uložit',
      'Favourite': 'Oblíbené',
      'Scan code': 'Naskenovat kód',
      'Connection': 'Připojení',
      'Sensors': 'Senzory',
      'Previous month': 'Předchozí měsíc',
      'Next month': 'Další měsíc',
      'Confirm': 'Potvrdit',
      'Previous': 'Předchozí',
      'Next': 'Další',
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
      'Decrease {label}': 'Snížit {label}',
      'Increase {label}': 'Zvýšit {label}',
      'Delete {name}': 'Smazat {name}',
      'Remove {name}': 'Odebrat {name}',
      'Water': 'Voda',
      'Weight': 'Hmotnost',
      'Reps': 'Opakování',
      'Pace': 'Tempo',
      // Bulk UI localisation pass: strings that were rendered in English
      // regardless of the selected language until they were wrapped in .tr().
      '36h Carb Load Strategy': 'Strategie sacharidové superkompenzace 36h',
      '9:16 AI REEL / STORY STUDIO': '9:16 AI STUDIO PRO REELS / STORIES',
      'A coach week should be staged, not merely survived.':
          'Trenérský týden se má režírovat, ne jen přežít.',
      'A day arranged around leverage, not around empty hours.':
          'Den postavený kolem páky, ne kolem prázdných hodin.',
      'A premium progression system for PBs, calibrated by event type and current performance banding.':
          'Prémiový systém progrese pro PB, kalibrovaný podle typu disciplíny a aktuálního výkonnostního pásma.',
      'A strong activity detail should not stop at interpretation. It should make the next smart action obvious.':
          'Dobrý detail aktivity nemá skončit u interpretace. Má ti jasně ukázat další chytrý krok.',
      'A strong plan is not just physiologically smart. It also survives real weeks, protects key sessions, and recovers quickly when things slip.':
          'Silný plán není jen fyziologicky chytrý. Přežije i reálné týdny, ochrání klíčové tréninky a rychle se zotaví, když se něco zvrtne.',
      'AI Supercompensation': 'AI Superkompenzátor',
      'ATHLETICS PB STORY': 'ATLETICKÁ PB STORY',
      'Accept Result': 'Přijmout výsledek',
      'Acceptable Use': 'Přijatelné užívání',
      'Acceptance of Terms': 'Souhlas s podmínkami',
      'Action Steps': 'Konkrétní kroky',
      'Active Source Layer': 'Aktivní zdrojová vrstva',
      'Activity Feed': 'Kanál aktivit',
      'just now': 'právě teď',
      'Friend': 'Přítel',
      'Activity saved to training log':
          'Aktivita uložena do tréninkového deníku',
      'Adaptation opportunities': 'Příležitosti k adaptaci',
      'Adaptation scorecard': 'Hodnocení adaptace',
      'Add Record': 'Přidat záznam',
      'Add another discipline': 'Přidat další disciplínu',
      'Add your own item to the database and library':
          'Přidej si vlastní položku do databáze a knihovny',
      'Advanced Metrics': 'Pokročilé metriky',
      'Anytime': 'Kdykoli',
      'Apple Watch can flow in cleanly through Apple Health. Garmin and COROS can feed the same dashboard too when they sync into Apple Health or Health Connect.':
          'Apple Watch se dají čistě napojit přes Apple Health. Garmin a COROS můžou plnit stejný přehled taky, pokud se synchronizují do Apple Health nebo Health Connect.',
      'Athlete Academy': 'Akademie atleta',
      'Athlete blueprint': 'Plán atleta',
      'Athletics Leaderboard': 'Atletický žebříček',
      'Athletics Watchlist': 'Sledovaní atleti',
      'Automatically recalculated from your saved activities and current filters.':
          'Automaticky přepočítáno z tvých uložených aktivit a aktuálních filtrů.',
      'Autopilot cues': 'Pokyny autopilota',
      'Avg readiness': 'Prům. připravenost',
      'BACK': 'ZPĚT',
      'BENEFITS & PHYSIOLOGY': 'PŘÍNOSY & FYZIOLOGIE',
      'BIOENERGETICS MAP': 'MAPA BIOENERGETIKY',
      'Barcode not found': 'Čárový kód nenalezen',
      'Basic Information': 'Základní informace',
      'Behavior goals': 'Cíle v chování',
      'Benchmark gaps': 'Mezery oproti benchmarkům',
      'Block momentum': 'Dynamika bloku',
      'Block narrative': 'Příběh bloku',
      'Block roadmap': 'Plán bloku',
      'Build your equipment locker': 'Vybuduj si svou skříňku s vybavením',
      'Built in RUNCYRA': 'Vytvořeno v RUNCYRA',
      'By accessing or using RUNCYRA ("the App"), you agree to be bound by these Terms of Service. If you do not agree to these terms, please do not use the App.':
          'Přístupem k aplikaci RUNCYRA („aplikace“) nebo jejím používáním souhlasíš s těmito podmínkami služby. Pokud s těmito podmínkami nesouhlasíš, aplikaci prosím nepoužívej.',
      'SHOW 3D': 'ZOBRAZIT 3D',
      'HIDE 3D': 'SKRÝT 3D',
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
      'Chronic Load & TSB': 'Chronická zátěž & TSB',
      'CLAIM REWARD': 'VYZVEDNOUT ODMĚNU',
      'COACH NOTES': 'POZNÁMKY TRENÉRA',
      'Camera': 'Fotoaparát',
      'Change route': 'Změnit trasu',
      'Changes to Terms': 'Změny podmínek',
      'Changes to This Policy': 'Změny těchto zásad',
      'Checklist': 'Kontrolní seznam',
      'Choose Photo Source': 'Vyber zdroj fotky',
      'Clear filters': 'Zrušit filtry',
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
      'Coach signal': 'Signál trenéra',
      'Coach snapshot': 'Trenérský souhrn',
      'Coach transparency': 'Transparentnost trenéra',
      'Coach trust summary': 'Shrnutí důvěry v trenéra',
      'Coach week': 'Koučův týden',
      'Coach week outlook': 'Trenérův výhled na týden',
      'Complete rest. Keep the day psychologically easy too.':
          'Úplný odpočinek. Ať je ten den lehký i psychicky.',
      'Compliance forecast': 'Předpověď dodržování plánu',
      'Confidence': 'Spolehlivost',
      'Confidence pulse': 'Puls důvěry',
      'Connect heart rate, pace, or power streams to unlock this view.':
          'Připoj streamy tepové frekvence, tempa nebo výkonu a odemkni tento pohled.',
      'Connected data': 'Propojená data',
      'Consistency economics': 'Ekonomika konzistence',
      'Consistency rescue': 'Záchrana konzistence',
      'Contact Us': 'Kontaktuj nás',
      'Control tower': 'Řídicí věž',
      'Cost of aggression': 'Cena agresivity',
      'Create a new ladder and start tracking what unlocks each next tier.':
          'Vytvoř nový žebříček a začni sledovat, co odemyká každý další stupeň.',
      'Current tier progress': 'Postup v aktuálním stupni',
      'Cycle Command Center': 'Řídicí centrum cyklu',
      'Cycle structure': 'Struktura cyklu',
      'DECISION SUPPORT ENGINE': 'SYSTÉM PODPORY ROZHODOVÁNÍ',
      'DEMO': 'DEMO',
      'Daily Recovery Cockpit': 'Denní přehled regenerace',
      'Daily and weekly challenges should feel like a live mission board, not a passive checklist. This is where return pressure stays visible between meets.':
          'Denní a týdenní výzvy mají působit jako živá nástěnka misí, ne jako pasivní seznam úkolů. Právě tady zůstává mezi závody vidět tlak na návrat.',
      'Daily coach call': 'Denní rozhodnutí kouče',
      'Data Storage and Security': 'Ukládání dat a zabezpečení',
      'Data and Accuracy': 'Data a přesnost',
      'Data quality audit': 'Audit kvality dat',
      'Date': 'Datum',
      'Day Planner': 'Plánovač dne',
      'Day mission': 'Mise dne',
      'Decision debt': 'Rozhodovací dluh',
      'Decision windows': 'Okna pro rozhodnutí',
      'Default': 'Výchozí',
      'Delete Record': 'Smazat záznam',
      'Description': 'Popis',
      'Description of Service': 'Popis služby',
      'Discard': 'Zahodit',
      'Disciplines': 'Disciplíny',
      'Distribution': 'Rozložení',
      'Durability watch': 'Sledování odolnosti',
      'ELITE TIMING ARCHITECTURE': 'ELITNÍ ARCHITEKTURA ČASOVÁNÍ',
      'ENTER RACE': 'VSTOUPIT DO ZÁVODU',
      'EVENT SCHEDULE': 'PROGRAM ZÁVODŮ',
      'EXPORT TO REELS / STORIES': 'EXPORTOVAT DO REELS / STORIES',
      'Each card should answer one question fast: is this venue worth another check, and why now?':
          'Každá karta má rychle odpovědět na jednu otázku: stojí tohle místo za další kontrolu, a proč právě teď?',
      'Each phase has a job, and most wasted weeks come from drifting away from that job without noticing.':
          'Každá fáze má svůj úkol a většina promarněných týdnů vzniká tím, že se od něj nepozorovaně odchýlíš.',
      'Edit Name': 'Upravit jméno',
      'Educational content only. For medical conditions, eating disorders, or persistent symptoms (fatigue, injuries, GI issues), involve a qualified clinician or sports dietitian.':
          'Pouze vzdělávací obsah. Při zdravotních potížích, poruchách příjmu potravy nebo přetrvávajících příznacích (únava, zranění, trávicí obtíže) se obrať na kvalifikovaného lékaře nebo sportovního dietologa.',
      'Elevation': 'Převýšení',
      'Elevation Profile': 'Výškový profil',
      'Evening': 'Večer',
      'Event proximity pressure': 'Tlak blížícího se závodu',
      'Execution checkpoints': 'Kontrolní body provedení',
      'Execution robustness': 'Robustnost provedení',
      'Execution simplicity': 'Jednoduchost provedení',
      'Export the current coach horizon to calendar to unlock execution scoring, post-workout reviews, and debrief quality.':
          'Exportuj aktuální trenérský horizont do kalendáře a odemkneš hodnocení provedení, rozbory po tréninku a kvalitu debriefingu.',
      'Failure mode radar': 'Radar možných selhání',
      'Fallback options': 'Náhradní varianty',
      'Fantasy board is full. Remove one ticket before adding another.':
          'Fantasy tabule je plná. Než přidáš další tiket, jeden odeber.',
      'Fetching nutrition data...': 'Načítám data o výživě...',
      'Focus ladder': 'Žebříček zaměření',
      'Forge mission': 'Vytvořit misi',
      'Freshness budget': 'Rozpočet čerstvosti',
      'Freshness is a resource. The coach should show where it needs to be protected and where it is most likely to leak away.':
          'Čerstvost je zdroj. Kouč má ukázat, kde ji chránit a kde nejspíš uteče.',
      'Friction map': 'Mapa tření',
      'Fueling intervention': 'Zásah do doplňování energie',
      'Functional Age': 'Funkční věk',
      'GAMEDAY PROTOCOL': 'PROTOKOL PRO ZÁVODNÍ DEN',
      'Gallery': 'Galerie',
      'Gear': 'Vybavení',
      'Goal pressure alignment': 'Sladění tlaku na cíl',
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
      'If the day does not feel the way the plan expected, these are the next safest decisions.':
          'Když den nevychází tak, jak plán počítal, tohle jsou nejbezpečnější další rozhodnutí.',
      'If you have any questions about these Terms of Service, please contact us through the app or email us at support@runcyra.com.':
          'Pokud máš k těmto Podmínkám služby jakékoli otázky, kontaktuj nás v aplikaci nebo nám napiš na support@runcyra.com.',
      'If you have any questions about this Privacy Policy, please contact us through the app or email us at support@runcyra.com.':
          'Pokud máš jakékoli dotazy k těmto zásadám ochrany osobních údajů, kontaktuj nás prosím v aplikaci nebo e-mailem na support@runcyra.com.',
      'If-then rules': 'Pravidla když–tak',
      'Illness flag': 'Příznak nemoci',
      'Import Activities': 'Importovat aktivity',
      'Improve': 'Vylepšit',
      'Information We Collect': 'Údaje, které shromažďujeme',
      'Injury-sensitive mode': 'Režim citlivý na zranění',
      'Intellectual Property': 'Duševní vlastnictví',
      'Intensity distribution': 'Rozložení intenzity',
      'Intensity ladder': 'Žebříček intenzity',
      'Introduction': 'Úvod',
      'Key Concepts': 'Klíčové pojmy',
      'Key session map': 'Mapa klíčových tréninků',
      'LANE': 'DRÁHA',
      'Lanes & Signals': 'Dráhy & signály',
      'Last updated: April 2026': 'Poslední aktualizace: duben 2026',
      'Launch': 'Spustit',
      'Level A Supplement Library': 'Knihovna doplňků úrovně A',
      'Limitation of Liability': 'Omezení odpovědnosti',
      'Load distribution': 'Rozložení zátěže',
      'Load honesty': 'Poctivost zátěže',
      'Log': 'Zapsat',
      'Log Activity': 'Zaznamenat aktivitu',
      'Log what actually happened so the coach can judge execution quality and adapt the next week more intelligently.':
          'Zapiš, co se doopravdy stalo, aby kouč mohl posoudit kvalitu provedení a chytřeji upravit další týden.',
      'Main contributors': 'Hlavní faktory',
      'Manual': 'Ručně',
      'Map Conquest': 'Dobývání mapy',
      'Map conquest contribution': 'Příspěvek k dobývání mapy',
      'Meet Calendar': 'Kalendář závodů',
      'Meet Radar': 'Radar závodů',
      'Meet Radar turns raw leaderboard rows into a quick venue briefing so the athletics tab feels alive, recent, and worth reopening.':
          'Meet Radar mění holé řádky výsledkové listiny v rychlý briefing z místa závodu, takže atletická záložka působí živě, aktuálně a stojí za to ji otevřít znovu.',
      'Micro-cycle verdict': 'Verdikt mikrocyklu',
      'Micronutrient Optimization': 'Optimalizace mikroživin',
      'Minimum effective week': 'Minimální účinný týden',
      'Minutes': 'Minuty',
      'Mission Pressure': 'Tlak mise',
      'Morning': 'Ráno',
      'Next best actions': 'Další nejlepší kroky',
      'Next move': 'Další krok',
      'No activities yet.': 'Zatím žádné aktivity.',
      'No activity stream available yet':
          'Zatím není k dispozici žádný stream aktivit',
      'No equipment': 'Žádné vybavení',
      'No fantasy tickets drafted yet. Start with one leader and one watchlist-backed athlete so the board has both safety and tension.':
          'Zatím sis nesestavil žádný fantasy tiket. Začni jedním lídrem a jedním atletem ze sledovaných, ať má nástěnka jistotu i napětí.',
      'No hard work planned today. Keep movement easy and let recovery do the real work.':
          'Na dnešek není v plánu žádná tvrdá práce. Drž pohyb v lehkém tempu a nech pracovat regeneraci.',
      'No meets matching filters found.':
          'Nenašly se žádné závody odpovídající filtrům.',
      'No route found in the imported file':
          'V importovaném souboru nebyla nalezena žádná trasa',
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
      'Glucose & Glycemic Response': 'Glukóza a glykemická odezva',
      'Nutrition saved and added to Library!':
          'Výživa uložena a přidána do Knihovny!',
      'Obnovit': 'Obnovit',
      'Open Event Hub': 'Otevřít centrum závodů',
      'Open athlete': 'Otevřít atleta',
      'Open athletics': 'Otevřít atletiku',
      'Open challenge forge': 'Otevřít kovárnu výzev',
      'Open creator mode': 'Otevřít režim tvůrce',
      'Open full readout': 'Otevřít kompletní přehled',
      'Open game': 'Otevřít hru',
      'Open module': 'Otevřít modul',
      'Open share cards': 'Otevřít karty ke sdílení',
      'Open training': 'Otevřít trénink',
      'Outdoor': 'Venkovní',
      'Outdoor sessions should visibly move the season map, not disappear after upload.':
          'Tréninky venku by měly viditelně pohnout mapou sezóny, ne zmizet po nahrání.',
      'Overlay Studio': 'Studio překryvů',
      'PERFORMANCE FOCUS': 'ZAMĚŘENÍ NA VÝKON',
      'PERFORMANCE NUTRITION EDUCATION': 'VZDĚLÁVÁNÍ O VÝKONNOSTNÍ VÝŽIVĚ',
      'PHASE GOAL': 'CÍL FÁZE',
      'Pain flag': 'Příznak bolesti',
      'Performance Card': 'Karta výkonu',
      'Performance Chart': 'Graf výkonnosti',
      'Performance Ladder': 'Výkonnostní žebřík',
      'Periodization Module': 'Modul periodizace',
      'Personal Records': 'Osobní rekordy',
      'Phase exit criteria': 'Kritéria pro ukončení fáze',
      'Phase fit': 'Soulad s fází',
      'Phase guardrails': 'Mantinely fáze',
      'Plan stability': 'Stabilita plánu',
      'Post-session readout': 'Výstup po tréninku',
      'Priority race': 'Prioritní závod',
      'Priority stack': 'Žebříček priorit',
      'Pro coach roadmap': 'Roadmapa pro trenéra',
      'Progress': 'Pokrok',
      'Progress snapshot': 'Snímek pokroku',
      'Progression timeline': 'Časová osa progrese',
      'Quick symptom logging': 'Rychlý zápis příznaků',
      'Quick take': 'Rychlé shrnutí',
      'Quick-add amount updated in Library.':
          'Množství pro rychlé přidání bylo v Knihovně upraveno.',
      'READINESS': 'PŘIPRAVENOST',
      'RECOMMENDED WORKOUTS': 'DOPORUČENÉ TRÉNINKY',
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
      'Readiness Breakdown': 'Rozpad připravenosti',
      'Readiness check-in': 'Kontrola připravenosti',
      'Readiness decay risk': 'Riziko poklesu připravenosti',
      'Readiness windows': 'Okna připravenosti',
      'Recipe ingredients': 'Ingredience receptu',
      'Recommended Stacks': 'Doporučené stacky',
      'Recovery Alerts': 'Upozornění na regeneraci',
      'Recovery confidence': 'Spolehlivost regenerace',
      'Recovery contour': 'Křivka regenerace',
      'Recovery ladder': 'Žebřík regenerace',
      'Recovery protocol': 'Regenerační protokol',
      'Rekordy': 'Rekordy',
      'Remove Default': 'Zrušit výchozí',
      'Remove route': 'Odebrat trasu',
      'Replan confidence': 'Jistota přeplánování',
      'Replan watch': 'Sledování přeplánování',
      'Resource allocation': 'Rozdělení zdrojů',
      'Rest or very light movement. Keep the day clean and let freshness come back.':
          'Odpočinek nebo velmi lehký pohyb. Nech den čistý a dej svěžesti čas se vrátit.',
      'Retry': 'Zkusit znovu',
      'Risk alerts': 'Upozornění na rizika',
      'Rival Pressure': 'Tlak soupeřů',
      'Route': 'Trasa',
      'Route imported successfully': 'Trasa byla úspěšně importována',
      'Route overlay': 'Překryv trasy',
      'SELECT DISCIPLINE': 'VYBER DISCIPLÍNU',
      'START LIST': 'STARTOVNÍ LISTINA',
      'Satellite': 'Satelitní',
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
      'Scan Food Barcode': 'Naskenovat čárový kód potraviny',
      'Season Journey': 'Cesta sezónou',
      'Season context': 'Kontext sezóny',
      'Season roadmap': 'Plán sezóny',
      'Select Duration': 'Vyber délku',
      'Select activities to import': 'Vyber aktivity k importu',
      'Selected splits': 'Vybrané mezičasy',
      'Serving Definition': 'Definice porce',
      'Session cost map': 'Mapa náročnosti tréninkových jednotek',
      'Set as Default': 'Nastavit jako výchozí',
      'Share a clean spotlight card so athletics feels like a story worth passing on, not only browsing.':
          'Sdílej čistou kartu highlightu, ať atletika působí jako příběh, který stojí za to poslat dál, ne jen prolistovat.',
      'Shareable athlete cards': 'Sdílitelné karty atleta',
      'Short signals worth your attention before you compare longer trends.':
          'Krátké signály, které stojí za pozornost dřív, než začneš porovnávat delší trendy.',
      'Signal blind spots': 'Slepá místa signálu',
      'Signals to carry forward': 'Signály, které si odnést dál',
      'Sledovat reklamu (+3 starty)': 'Sledovat reklamu (+3 starty)',
      'Sleep Need': 'Potřeba spánku',
      'Sleep Timing Coach': 'Trenér načasování spánku',
      'Social Hub': 'Sociální centrum',
      'Sources': 'Zdroje',
      'Split cues': 'Pokyny k mezičasům',
      'Splits': 'Mezičasy',
      'Stimulus coverage': 'Pokrytí stimulů',
      'Strain Target': 'Cílová zátěž',
      'Strategic patience': 'Strategická trpělivost',
      'Streaks with meaning': 'Série, které dávají smysl',
      'Stress balance': 'Bilance zátěže',
      'Strict low-fiber, high carb sequence (10g/kg BW) to saturate muscle glycogen stores.':
          'Přísná sekvence s nízkým obsahem vlákniny a vysokým příjmem sacharidů (10g/kg BW) pro nasycení svalových zásob glykogenu.',
      'Success markers': 'Ukazatele úspěchu',
      'Support bottleneck': 'Úzké místo podpory',
      'Support pressure': 'Tlak podpory',
      'TRAINING': 'TRÉNINK',
      'TRAINING STORY': 'PŘÍBĚH TRÉNINKU',
      'Tap a module for a practical deep dive (key concepts, numbers to remember, and action steps).':
          'Klepni na modul a otevřeš praktický rozbor (klíčové pojmy, čísla k zapamatování a konkrétní kroky).',
      'Tap the chart to inspect each point.':
          'Klepnutím na graf si prohlédneš jednotlivé body.',
      'Taper shield': 'Štít taperu',
      'Target goals updated!': 'Cíle byly aktualizovány!',
      'Termination': 'Ukončení',
      'Terrain': 'Terén',
      'The App and its original content, features, and functionality are owned by RUNCYRA and are protected by international copyright, trademark, and other intellectual property laws. You retain ownership of any data you submit to the App.':
          'Aplikace a její původní obsah, funkce a funkčnost jsou vlastnictvím RUNCYRA a jsou chráněny mezinárodními zákony o autorském právu, ochranných známkách a dalším duševním vlastnictví. Vlastnictví jakýchkoli dat, která do aplikace odešleš, zůstává tobě.',
      'The App may integrate with third-party services like Strava. Your use of these services is subject to their respective terms and privacy policies. We are not responsible for the content, practices, or availability of any third-party services.':
          'Aplikace se může propojovat se službami třetích stran, jako je Strava. Používání těchto služeb se řídí jejich vlastními podmínkami a zásadami ochrany osobních údajů. Neneseme odpovědnost za obsah, postupy ani dostupnost jakýchkoli služeb třetích stran.',
      'The biggest drivers versus the previous meaningful synced day.':
          'Největší faktory oproti poslednímu dni s relevantními synchronizovanými daty.',
      'The coach should make it obvious what matters most right now instead of treating every recommendation as equally urgent.':
          'Trenér má jasně ukázat, na čem teď nejvíc záleží, místo aby bral každé doporučení jako stejně naléhavé.',
      'The coach should show what it knows, what it is inferring, and what would make the decision sharper.':
          'Trenér má ukázat, co ví, co odhaduje a co by rozhodnutí zpřesnilo.',
      'The dashboard is connected, but it still needs a few usable Apple Health samples before today can be scored well.':
          'Přehled je připojený, ale potřebuje ještě pár použitelných vzorků z Apple Health, aby šel dnešek pořádně ohodnotit.',
      'The point of this board is not generic sharing. It gives the athlete a short list of outputs that already have narrative tension, useful proof, and a next move.':
          'Smysl téhle nástěnky není obecné sdílení. Dává atletovi krátký seznam výstupů, které už mají příběhové napětí, použitelný důkaz a další krok.',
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
      'These rules make the coach easier to use under pressure, because the response is already decided before the moment gets noisy.':
          'Tahle pravidla usnadňují používání kouče pod tlakem, protože reakce je rozhodnutá dřív, než se situace zamotá.',
      'Third-Party Integrations': 'Integrace třetích stran',
      'Third-Party Services': 'Služby třetích stran',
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
      'This ring is meant to make the trend readable in one glance first, then explain the number on tap.':
          'Tenhle prstenec má nejdřív udělat trend čitelný na jeden pohled a po ťuknutí teprve vysvětlit číslo.',
      'This will permanently delete this training session.':
          'Tento trénink se trvale smaže.',
      'To the maximum extent permitted by law, RUNCYRA shall not be liable for any indirect, incidental, special, consequential, or punitive damages, or any loss of profits or revenues, or loss of data arising out of your use or inability to use the App.':
          'V maximálním rozsahu povoleném zákonem neodpovídá RUNCYRA za žádné nepřímé, náhodné, zvláštní, následné ani sankční škody, ani za jakoukoli ztrátu zisku či příjmů nebo ztrátu dat vzniklou z tvého používání aplikace nebo z nemožnosti ji používat.',
      'Tomorrow preview': 'Náhled na zítřek',
      'Total': 'Celkem',
      'Training Calendar': 'Tréninkový kalendář',
      'Training identity': 'Tréninková identita',
      'Training load is high (>75%). Risk of injury elevated. Consider a Recovery session.':
          'Tréninková zátěž je vysoká (>75%). Riziko zranění je zvýšené. Zvaž regenerační trénink.',
      'Traveling to start': 'Přesun na start',
      'Body hotspots': 'Aktivní body těla',
      'High volume': 'Vysoký objem',
      'Standard workout': 'Běžný trénink',
      'Rest day': 'Volný den',
      'Enter a number greater than 0 for {field}{unit}.':
          'Zadejte číslo větší než 0 pro {field}{unit}.',
      'Enter a value between 0 and {max} for {field}{unit}.':
          'Zadejte hodnotu mezi 0 a {max} pro {field}{unit}.',
      'Enter 0 or a positive number for {field}{unit}.':
          'Zadejte 0 nebo kladné číslo pro {field}{unit}.',
      'Enter a whole number between {min} and {max} for {field}{unit}.':
          'Zadejte celé číslo mezi {min} a {max} pro {field}{unit}.',
      'Enter pace as mm:ss between 1:00 and 10:00.':
          'Zadejte tempo ve formátu mm:ss mezi 1:00 a 10:00.',
      'Enter a valid time greater than 0 (e.g. 10.45 or 4:18.20) in {unit}.':
          'Zadejte platný čas větší než 0 (např. 10.45 nebo 4:18.20) v {unit}.',
      'Enter a valid number greater than 0 (e.g. 7.85) in {unit}.':
          'Zadejte platné číslo větší než 0 (např. 7.85) v {unit}.',
      'Max heart rate must be greater than or equal to average heart rate.':
          'Maximální tep musí být větší nebo roven průměrnému tepu.',
      'Race result': 'Výsledek závodu',
      'Exporting bio-aura': 'Exportuji bio-auru',
      'Trend': 'Trend',
      'Try again': 'Zkusit znovu',
      'Use this for cold, fever, systemic symptoms, or feeling clearly unwell.':
          'Použij při nachlazení, horečce, celkových příznacích nebo když se zjevně necítíš dobře.',
      'Use this when there is a mechanical issue, not just normal fatigue.':
          'Použij to, když jde o mechanický problém, ne jen o běžnou únavu.',
      'User Accounts': 'Uživatelské účty',
      'VO2MAX ESTIMATE': 'ODHAD VO2MAX',
      'VO2 Max Estimate': 'Odhad VO2 Max',
      'Pace Zones': 'Zóny tempa',
      'Power Zones': 'Výkonnostní zóny',
      'Speed Zones': 'Rychlostní zóny',
      'Running Power Zones': 'Běžecké výkonnostní zóny',
      'Cycling Power Zones': 'Cyklistické výkonnostní zóny',
      'View all': 'Zobrazit vše',
      'WIND-AIDED': 'S PODPOROU VĚTRU',
      'Waiting for enough synced data':
          'Čeká se na dostatek synchronizovaných dat',
      'Waiting for signal': 'Čekání na signál',
      'We may integrate with third-party services like Strava. These services have their own privacy policies, and we encourage you to review them. We are not responsible for the privacy practices of any third-party services.':
          'Můžeme se integrovat se službami třetích stran, jako je Strava. Tyto služby mají vlastní zásady ochrany osobních údajů a doporučujeme ti je pročíst. Za postupy ochrany soukromí u služeb třetích stran neneseme odpovědnost.',
      'We may terminate or suspend your access to the App immediately, without prior notice, for any reason, including breach of these Terms. Upon termination, your right to use the App will cease.':
          'Tvůj přístup k aplikaci můžeme okamžitě a bez předchozího upozornění ukončit nebo pozastavit, a to z jakéhokoli důvodu včetně porušení těchto podmínek. Ukončením zaniká tvoje právo aplikaci používat.',
      'We may update this Privacy Policy from time to time. We will notify you of any changes by posting the new policy in the app and updating the "Last updated" date.':
          'Tyto zásady ochrany osobních údajů můžeme čas od času aktualizovat. O všech změnách tě budeme informovat zveřejněním nových zásad v aplikaci a aktualizací data "Poslední aktualizace".',
      'We reserve the right to modify these Terms at any time. We will notify you of significant changes by posting the updated terms in the App. Your continued use of the App after such modifications constitutes your acceptance of the modified terms.':
          'Vyhrazujeme si právo tyto Podmínky kdykoli změnit. Na významné změny tě upozorníme zveřejněním aktualizovaných podmínek v Aplikaci. Pokud Aplikaci po takových změnách používáš dál, vyjadřuješ tím souhlas s upravenými podmínkami.',
      'Week volatility': 'Volatilita týdne',
      'Weekly Review': 'Týdenní přehled',
      'Weekly architecture': 'Architektura týdne',
      'Weekly strategy memo': 'Týdenní strategické memo',
      'What To Do Today': 'Co dnes dělat',
      'What it means now': 'Co to teď znamená',
      'What the effort means': 'Co to úsilí znamená',
      'What to do': 'Co dělat',
      'What to log next': 'Co zapsat dál',
      'What today should look like, and how the next 6 days are likely to evolve if you follow the coach cleanly.':
          'Jak má vypadat dnešek a jak se nejspíš vyvine dalších 6 dní, když se budeš trenéra držet čistě.',
      'Why The Score Moved': 'Proč se skóre pohnulo',
      'Workout analysis': 'Analýza tréninku',
      'YOU': 'TY',
      'Your Rights': 'Tvoje práva',
      'Zone snapshot': 'Snímek zóny',
      'entries': 'záznamů',
      'kilometers': 'kilometry',
      'profile level': 'úroveň profilu',
      'session slots': 'tréninkových slotů',
      'tier': 'úroveň',
      '⚡ FIRED UP': '⚡ NABUZENÝ',
      '🔥 HOT': '🔥 ŽHAVÉ',
      'Pin': 'Připnout',
      'Unpin': 'Odepnout',
      'Cycle focus discipline': 'Přepnout hlavní disciplínu',
      'Previous workout': 'Předchozí trénink',
      'Next workout': 'Další trénink',
      'Decrease hours': 'Snížit hodiny',
      'Increase hours': 'Zvýšit hodiny',
      'Decrease minutes': 'Snížit minuty',
      'Increase minutes': 'Zvýšit minuty',
      // Second localisation wave.
      '(YOU)': '(TY)',
      '+100 GET': '+100 GET',
      '100% feature engagement! All registered features have active usage logs.':
          '100% zapojení funkcí! Všechny registrované funkce mají aktivní záznamy o používání.',
      '19:35 min (3:55/km)': '19:35 min (3:55/km)',
      '9:16 Story Studio': '9:16 Story Studio',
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
      'ACHIEVEMENTS': 'ÚSPĚCHY',
      'ACTIVE': 'AKTIVNÍ',
      'AI Shadow Duel': 'Duel se stínem AI',
      'AKCE': 'AKCE',
      'ANALYTICS & PRODUCT HEALTH': 'ANALYTIKA & STAV PRODUKTU',
      'Academy lesson marked as mastered.':
          'Lekce akademie označena jako zvládnutá.',
      'Academy progress should stay tied to real-world evidence instead of drifting into theory.':
          'Postup v akademii musí zůstat navázaný na reálné důkazy, ne sklouznout do teorie.',
      'Accent Color': 'Barva zvýraznění',
      'Accountability Coach': 'Kouč odpovědnosti',
      'Active protocol cleared.': 'Aktivní protokol byl zrušen.',
      'Adaptive Alerts': 'Adaptivní upozornění',
      'Adaptive Setup': 'Adaptivní nastavení',
      'Add': 'Přidat',
      'Add ingredients with an exact amount so this can be logged fast later.':
          'Přidej suroviny s přesným množstvím, ať se to dá později rychle zapsat.',
      'Alert Routing': 'Směrování upozornění',
      'All types': 'Všechny typy',
      'Athlete Card': 'Karta atleta',
      'Athlete Profile': 'Profil atleta',
      'Athlete card sharing was dismissed.':
          'Sdílení karty atleta bylo zrušeno.',
      'Away for ': 'Pryč na ',
      'BACKGROUND SYNC QUEUE MONITOR': 'MONITOR FRONTY SYNCHRONIZACE NA POZADÍ',
      'BPM': 'BPM',
      'Build meals that are actually good.':
          'Sestav jídla, která opravdu stojí za to.',
      'Build your own operating system': 'Postav si vlastní operační systém',
      'CALCULATED COMPARISON': 'VYPOČTENÉ SROVNÁNÍ',
      'CGM disconnected': 'CGM odpojen',
      'CLOSE': 'ZAVŘÍT',
      'CNS: ': 'CNS: ',
      'COACH': 'TRENÉR',
      'COACH ANALYSIS': 'ANALÝZA TRENÉRA',
      'COACH FEEDBACK': 'ZPĚTNÁ VAZBA TRENÉRA',
      'COMPETITION TYPE': 'TYP SOUTĚŽE',
      'COPY & SHARE': 'KOPÍROVAT A SDÍLET',
      'CORE SYSTEM CONNECTIVITY': 'PŘIPOJENÍ JÁDRA SYSTÉMU',
      'CRIT': 'CRIT',
      'CYBER DECK: SYSTEM HEALTH': 'CYBER DECK: STAV SYSTÉMU',
      'Cena': 'Cena',
      'Cena kompletu': 'Cena kompletu',
      'Challenge Control Center': 'Řídicí centrum výzev',
      'Challenges that steer behaviour, not just celebrate it.':
          'Výzvy, které chování usměrňují, ne ho jen oslavují.',
      'Choose a sensor path. This app uses CGM as a trust multiplier for meal decoding, not just as another raw graph.':
          'Vyber cestu se senzorem. Tahle aplikace používá CGM jako násobič důvěry při dekódování jídla, ne jako další syrový graf.',
      'Choose the right alert force, not just the right alert topic.':
          'Zvol správnou sílu upozornění, ne jen správné téma.',
      'Clear': 'Vymazat',
      'Moderate': 'Střední',
      'Quadriceps': 'Kvadriceps',
      'Just now': 'Právě teď',
      'EXHALE': 'VÝDECH',
      'Relative air humidity:': 'Relativní vlhkost vzduchu:',
      'no data': 'bez dat',
      'Your cells excelled this week! Mitochondrial respiration ran at full capacity and Zone 2 lipid oxidation dominated as your energy substrate, building a rock-solid endurance base.':
          'Vaše buňky tento týden excelovaly! Mitochondriální dýchání běželo naplno a metabolismus v zóně 2 buduje pevný vytrvalostní základ.',
      'A week of pure fire! Muscle oxygenation SmO2 dipped into anaerobic depletion during intervals, building raw muscular power and lactate tolerance.':
          'Týden čistého ohně! Svalová oxygenace SmO2 klesala v intervalech k anaerobnímu vyčerpání a posílila toleranci laktátu.',
      'Masterful balance and deep recovery. Focused coherent HRV breathing and active recovery kept your HPA stress axis balanced and your nervous system calm.':
          'Mistrovská rovnováha a hluboké zotavení. Dechový biofeedback a aktivní regenerace udržely nervovou soustavu klidnou.',
      'Total command over clan territories! You captured 14 new city districts, won AR geolocation battles, and scored record guild points.':
          'Absolutní nadvláda nad klanovými revíry! Dobyli jste 14 nových čtvrtí a získali rekordní cechovní body.',
      'Weekly Bio-Aura': 'Týdenní bio-aura',
      'Generate a visual summary of your weekly physiological identity. Your glowing plasma bio-aura is built to stand out on social feeds.':
          'Vygenerujte vizuální přehled vaší týdenní fyziologické identity. Zářící plazmová bio-aura vynikne na sociálních sítích.',
      'EXPORTING BIO-AURA: {percent}%': 'EXPORTUJI BIO-AURU: {percent}%',
      'Aura saved for Instagram!': 'Aura uložena pro Instagram!',
      'PULSING PLASMA AURA (WRAPPED STYLE)':
          'PULZUJÍCÍ PLAZMOVÁ AURA (WRAPPED STYL)',
      'WEEKLY PHYSIOLOGICAL IDENTITY:': 'TÝDENNÍ FYZIOLOGICKÁ IDENTITA:',
      'BEAST': 'BESTIE',
      'STORM': 'BOUŘE',
      'FLOW': 'PRŮTOK',
      'SOVEREIGN': 'VLADAŘ',
      'WEEKLY AURA SUMMARY': 'TÝDENNÍ SHRNUTÍ AURY',
      'PLASMA PULSE SPEED': 'RYCHLOST PULZOVÁNÍ PLAZMY',
      'AURA GLOW INTENSITY': 'INTENZITA ZÁŘE AURY',
      'VIRAL WATERMARK & REFERRAL QR': 'VODOZNAK A REFERRAL QR',
      'SHARE BIO-AURA TO INSTAGRAM STORIES':
          'SDÍLET BIO-AURU NA INSTAGRAM STORIES',
      'Thanks for sharing on social feeds. Your cells received an energy boost!':
          'Děkujeme za sdílení na sociálních sítích. Vaše buňky získaly energetický impuls!',
      'CLOSE MATRIX': 'ZAVŘÍT MATRIX',
      'Enter a whole number between 101 and 249 bpm.':
          'Zadejte celé číslo mezi 101 a 249 tepy/min.',
      'Enter a whole number between 31 and 119 bpm.':
          'Zadejte celé číslo mezi 31 a 119 tepy/min.',
      'Resting HR must be lower than Max HR.':
          'Klidový tep musí být nižší než maximální tep.',
      'Enter a whole number between 40 and 400 mg/dL.':
          'Zadejte celé číslo mezi 40 a 400 mg/dL.',
      'Enter a positive amount between 0.1 and 10000 {unit}.':
          'Zadejte kladné množství mezi 0,1 a 10000 {unit}.',
      'Enter a recipe name (e.g., Post-run smoothie).':
          'Zadejte název receptu (např. Regenerační smoothie).',
      'Add at least one ingredient before saving.':
          'Před uložením přidejte alespoň jednu ingredienci.',
      'Enter a model name (e.g., Vaporfly 3).':
          'Zadejte název modelu (např. Vaporfly 3).',
      'Expand sheet': 'Rozbalit panel',
      'Collapse sheet': 'Sbalit panel',
      'Close sheet': 'Zavřít panel',
      'Active Recovery': 'Aktivní odpočinek',
      'Inactive': 'Neaktivní',
      'HEEL': 'PATA (Heel)',
      'Interval phase progress': 'Průběh intervalové fáze',
      'month': 'měsíc',
      'Runner started workout (waiting to exit privacy zone)...':
          'Běžec vyrazil na trénink (čeká se na opuštění bezpečné zóny)...',
      'Privacy protection active': 'Ochrana soukromí aktivní',
      '{label} sent!': '{label} odesláno!',
      'Live tracking actions': 'Akce živého sledování',
      'ideal': 'ideální',
      'Compare with another workout': 'Porovnat s jiným tréninkem',
      'You need at least one other workout in your log to compare.':
          'Pro porovnání potřebuješ v deníku alespoň jeden další trénink.',
      'The closest matching workouts are sorted at the top.':
          'Nejbližší podobné tréninky jsou seřazeny nahoře.',
      'Overlay save was cancelled.': 'Uložení overlaye bylo zrušeno.',
      'Overlay sharing was cancelled.': 'Sdílení overlaye bylo zrušeno.',
      'Overlay sharing failed: {error}':
          'Sdílení overlaye se nepovedlo: {error}',
      'Overlay is not ready yet.': 'Overlay ještě není připravený.',
      'Failed to render PNG.': 'Nepodařilo se vyrenderovat PNG.',
      'Overlay saved to Photos.': 'Overlay uložen do fotek.',
      'Overlay saved to {path}': 'Overlay uložen do {path}',
      'Download a PNG for the whole activity, route map, or a combined overlay with selected splits.':
          'Stáhni si PNG pro celou aktivitu, mapu trasy nebo jeden společný overlay se zvolenými splity.',
      'Light text': 'Světlý text',
      'White': 'Bílá',
      'Black': 'Černá',
      'Font size': 'Velikost písma',
      'Column count': 'Počet sloupců',
      'Clean route overlay for sharing': 'Čistý route overlay pro sdílení',
      'Turn the activity into a shareable story card for Instagram, WhatsApp, or camera roll.':
          'Proměň aktivitu ve sdílitelnou story kartu pro Instagram, WhatsApp nebo camera roll.',
      'Highly demanding endurance stimulus':
          'Vysoce náročný vytrvalostní stimul',
      'Optimal aerobic capacity development':
          'Optimální rozvoj aerobní kapacity',
      'Aerobic base maintenance': 'Udržovací aerobní základ',
      'COMPLETED DISTANCE': 'DOKONČENÁ VZDÁLENOST',
      'Moving time: {time}': 'Čistý čas: {time}',
      'Total: {time}': 'Celkový: {time}',
      'Best: {pace}': 'Nejlepší: {pace}',
      'Even pace': 'Rovnoměrné tempo',
      'Effort: {rpe}/10': 'Úsilí: {rpe}/10',
      'Elevation gain': 'Nastoupáno',
      'POWER': 'VÝKON',
      'CADENCE & LOAD': 'KADENCE & ZÁTĚŽ',
      'Cardiovascular load': 'Zátěž kardiovaskuláru',
      'Recommended recovery: {hours} hours':
          'Doporučená regenerace: {hours} hodin',
      'BIOMECHANICS & GAIT ANALYSIS': 'BIOMECHANIKA & GAIT ANALÝZA',
      'Biometric breakdown of ground contact time, vertical oscillation, and landing impact pressure based on your run.':
          'Biometrický rozbor doby kontaktu se zemí, vertikální oscilace a zátěžového tlaku při dopadu na základě vašeho běhu.',
      'MIDFOOT': 'STŘED (Midfoot)',
      'FOREFOOT': 'ŠPIČKA (Forefoot)',
      'GROUND CONTACT TIME (GCT)': 'KONTAKT SE ZEMÍ (GCT)',
      'VERTICAL OSCILLATION': 'VERTIKÁLNÍ OSCILACE',
      'Center-of-mass bounce height': 'Výška odrazu těžiště',
      'FLIGHT RATIO': 'LETECKÝ POMĚR',
      'Flight time vs stance time': 'Doba letu vůči opoře',
      'Limb loading symmetry': 'Symetrie zatížení končetin',
      'COACH BIOMECHANICAL ASSESSMENT': 'BIOMECHANICKÝ POSUDEK TRENÉRA',
      'Heel-strike generates a sharp initial impact transient that travels through the knees and hips toward the spine, limiting elastic energy return. Shorten your stride slightly, raise cadence toward 176+ spm, and land closer under your center of mass for a smoother midfoot transition.':
          'Dopad přes patu generuje vysokou okamžitou rázovou vlnu, která se šíří přes kolena a kyčle až do páteře. Zkraťte mírně krok, zvyšte kadenci na 176+ spm a dopadejte více pod těžiště.',
      'Midfoot-strike is biomechanically the most efficient! It markedly lowers braking forces on landing and distributes impact evenly across the calf, Achilles tendon, and arch, maximizing stretch-shortening elastic recoil and conserving energy on longer runs.':
          'Dopad přes střed chodidla je biomechanicky nejefektivnější! Snižuje brzdné síly, rovnoměrně rozkládá náraz a šetří energii při delších bězích.',
      'Forefoot-strike is typical of sprinters and fast runners. It unloads the knees significantly but places high stress on the Achilles tendon and calves. On long runs it can cause early calf fatigue or cramping; maintain ankle mobility and balance load with stretching.':
          'Dopad přes přední část chodidla ulevuje kolenům, ale klade vysoké nároky na achilovku a lýtka. Udržujte mobilitu kotníku a kompenzujte zátěž protahováním.',
      'Export summary, route, and splits as PNG.':
          'Export souhrnu, trasy a splitů do PNG.',
      'Select at least one split': 'Vyber aspoň jeden split',
      '{selected} of {total} splits in one PNG':
          '{selected} z {total} splitů v jednom PNG',
      'Select at least one split to export the split overlay.':
          'Pro export split overlaye je potřeba vybrat alespoň jeden split.',
      '{label} · {count} splits': '{label} · {count} splitů',
      'METABOLIC PROFILE & VENTILATION': 'METABOLICKÝ PROFIL & VENTILACE',
      'Insufficient data for threshold analysis':
          'Nedostatek dat pro analýzu prahů',
      'This run does not contain enough continuous heart rate and pace telemetry to reliably estimate virtual VT1/VT2 ventilatory thresholds and substrate oxidation.':
          'Tento běh neobsahuje dostatek kontinuálních dat tepu a tempa pro odhad prahů VT1/VT2 a spalování substrátů.',
      'Run graded VT1/VT2 metabolic test':
          'Provést stupňovaný metabolický test VT1/VT2',
      'Spiroergometry & Substrates': 'Spiroergometrie & Substráty',
      'SUBSTRATE OXIDATION DURING RUN': 'SPALOVÁNÍ SUBSTRÁTŮ ZA BĚH',
      '{grams} g fat': '{grams} g tuků',
      'TIME IN VENTILATORY ZONES': 'ČAS VE VENTILAČNÍCH ZÓNÁCH',
      'Mixed zone': 'Smíšená zóna',
      'Glycolytic': 'Glykolytická',
      'Workout text': 'Text tréninku',
      'Please enter workout text.': 'Zadejte prosím text tréninku.',
      'Please enter a name.': 'Zadejte prosím jméno.',
      'Please enter a power value.': 'Zadejte prosím hodnotu výkonu.',
      'Please enter a performance value.': 'Zadejte prosím hodnotu výkonu.',
      'Please enter plan text.': 'Zadejte prosím text plánu.',
      'Please enter a plan title.': 'Zadejte prosím název plánu.',
      'Edit workout title': 'Upravit název tréninku',
      'Workout title': 'Název tréninku',
      'Please enter a workout title.': 'Zadejte prosím název tréninku.',
      'Build name': 'Název sestavy',
      'Please enter a build name.': 'Zadejte prosím název sestavy.',
      'Please enter a route name.': 'Zadejte prosím název trasy.',
      'Pan map': 'Posouvat mapu',
      'Pan north': 'Posunout na sever',
      'Pan south': 'Posunout na jih',
      'Pan east': 'Posunout na východ',
      'Pan west': 'Posunout na západ',
      'Pan up': 'Posunout nahoru',
      'Pan down': 'Posunout dolů',
      'Pan left': 'Posunout doleva',
      'Pan right': 'Posunout doprava',
      'Sticker export': 'Export samolepky',
      'Running tools': 'Běžecké nástroje',
      'Strength workout history': 'Historie silových tréninků',
      'Log exercise set': 'Zapsat sérii cviku',
      'Voice coach': 'Hlasový trenér',
      'Add exercise': 'Přidat cvik',
      'Day details': 'Detail dne',
      'Import preview': 'Náhled importu',
      'Edit volume goal': 'Upravit cíl objemu',
      'Workout review': 'Hodnocení tréninku',
      'Upgrade details': 'Detail vylepšení',
      'Export to watch': 'Export do hodinek',
      'Edit workout day': 'Upravit tréninkový den',
      'Overlay studio': 'Studio překrytí',
      'Achievement details': 'Detail úspěchu',
      'Meet details': 'Detail závodu',
      'Stats': 'Statistiky',
      '3D ballistic trajectory': '3D balistická trajektorie',
      'Item details': 'Detail položky',
      'Loadout': 'Výbava',
      'Rival details': 'Detail soupeře',
      'Build presets': 'Předvolby sestavení',
      'Start blocks': 'Startovní bloky',
      'Athlete connected': 'Atlet připojen',
      'Sport and bike type': 'Typ sportu a kola',
      'Route export options': 'Možnosti exportu trasy',
      'Add food': 'Přidat jídlo',
      'Climate hydration plan': 'Plán hydratace podle počasí',
      'Edit meal': 'Upravit jídlo',
      'Education module': 'Vzdělávací modul',
      'Add ingredient': 'Přidat ingredienci',
      'Privacy zones': 'Privátní zóny',
      'Shoe rotation': 'Rotace obuvi',
      'Streak wager': 'Sázka na sérii',
      'Race predictor algorithm': 'Algoritmus predikce závodu',
      'Pace and split calculator': 'Kalkulačka tempa a mezičasů',
      'Import workout': 'Importovat trénink',
      'Habit impact journal': 'Deník vlivu návyků',
      'Athlete connections': 'Propojení atletů',
      'Reel story export': 'Export video příběhu',
      'Workout share card': 'Karta sdílení tréninku',
      'Run finisher share card': 'Karta sdílení běhu',
      'Territory share card': 'Karta sdílení území',
      'Territory command': 'Správa území',
      'Quick add distance': 'Rychlé přidání vzdálenosti',
      'Edit power zones': 'Upravit zóny výkonu',
      'Metabolic ramp test': 'Metabolický rampový test',
      'Shoe editor': 'Editor obuvi',
      'Close pan controls': 'Zavřít ovládání posunu',
      'Inspect territory at center': 'Prozkoumat území ve středu',
      'Set privacy zone at map center': 'Nastavit privátní zónu ve středu mapy',
      'Break-in': 'Záběh',
      'Wearing': 'Opotřebení',
      'Depart now': 'Odjezd nyní',
      'Map location': 'Pozice na mapě',
      'Destination': 'Cíl',
      'Close weather': 'Zavřít počasí',
      'Nearby loop': 'Výlet po okolí',
      'Tomorrow morning (8:00)': 'Zítra ráno (8:00)',
      'Departure time': 'Čas odjezdu',
      'Add stop': 'Přidat zastávku',
      'No results found': 'Žádné výsledky nenalezeny',
      'Shoe wear forecast': 'Předpověď opotřebení bot',
      'Done!': 'Hotovo!',
      'Loop generator (Nearby loop)': 'Generátor okruhů („Výlet po okolí“)',
      'Now': 'Nyní',
      'EXCELLENT': 'VYNIKAJÍCÍ',
      'Plan "{title}" added to calendar ({count} scheduled workouts)':
          'Plán „{title}“ byl zařazen do kalendáře ({count} naplánovaných tréninků)',
      'Error saving plan: {error}': 'Chyba při ukládání plánu: {error}',
      'WORKOUT TYPE:': 'TYP TRÉNINKU:',
      'Easy Run': 'Volný běh',
      'Long Run': 'Dlouhý běh',
      'Workout name': 'Název tréninku',
      'Decrease distance': 'Snížit vzdálenost',
      'Increase distance': 'Zvýšit vzdálenost',
      'Time (min)': 'Čas (minut)',
      'Decrease duration': 'Snížit délku',
      'Increase duration': 'Zvýšit délku',
      'Notes / Workout description': 'Poznámka / Popis tréninku',
      'Save day edits': 'Uložit úpravy dne',
      'New running workout': 'Nový běžecký trénink',
      '8 km easy run': '8 km volný běh',
      'Original scanned plan text': 'Původní rozpoznaný text plánu',
      'You can fix OCR errors from the photo and re-analyze the plan.':
          'Můžete opravit chyby v textu z fotky a nechat plán znovu přepočítat.',
      'Plan text': 'Text plánu',
      'Re-analyze and recalculate': 'Znovu analyzovat a přepočítat',
      'Rename plan': 'Přejmenovat plán',
      'Plan title': 'Název plánu',
      'Focus: {focus}': 'Zaměření: {focus}',
      'Show original text': 'Zobrazit původní text',
      'WEEKLY SCHEDULE (TAP TO EDIT)': 'HARMONOGRAM TÝDNE (KLEPNUTÍM UPRAVTE)',
      '+ Add another day to plan': '+ Přidat další den do plánu',
      'Save to training calendar': 'Uložit do tréninkového kalendáře',
      'TOTAL RUNNING': 'BĚH CELKEM',
      'RUNNING DAYS': 'BĚŽECKÉ DNY',
      'Target: {dist}': 'Cíl: {dist}',
      'Structured interval phases:': 'Strukturované fáze intervalu:',
      'Cooldown': 'Výklus',
      'Export error: {error}': 'Chyba při exportu: {error}',
      'Export intervals to watch': 'Export intervalů do hodinek',
      'Send {name} directly to Garmin Connect, COROS, or Apple Watch.':
          'Odešli {name} přímo do Garmin Connect, COROS nebo Apple Watch.',
      'For Forerunner, Fenix, Epix. Opens in Garmin Connect.':
          'Pro Forerunner, Fénix, Epix. Otevře se v Garmin Connect.',
      'watchOS 10+ structured workout file.':
          'watchOS 10+ strukturovaný tréninkový soubor.',
      'For Pace, Apex, Vertix. Syncs via COROS app.':
          'Pro Pace, Apex, Vertix. Synchronizace přes COROS aplikaci.',
      'Daily & Circadian Patterns': 'Circadiánní rytmus',
      'Chronotype': 'Chronotyp',
      'Owl': 'Sova',
      'Neutral': 'Střední',
      'Shift Work': 'Směnný provoz',
      'Rotating': 'Směny',
      'Night': 'Noční',
      'Preferred Workout Time': 'Preferovaný čas tréninku',
      'Work Stress Score': 'Stres v práci',
      'Burnout alert': 'Riziko vyhoření',
      'Constraints & Flexibility': 'Omezení a časová flexibilita',
      'Number of Kids': 'Počet dětí',
      'Daily Commute (min)': 'Denní dojíždění (min)',
      'Weekend Flexibility': 'Víkendová flexibilita',
      'Rigid schedule': 'Pevný rozvrh',
      'Highly flexible': 'Vysoce flexibilní',
      'Early Wakeup Willingness': 'Ochota brzy vstávat',
      'Willing': 'Bez problému',
      'Double-Day Tolerance': 'Tolerance dvoufázových tréninků',
      'Work Peaks & Travel': 'Pracovní špičky a cestování',
      'Work Peak Periods': 'Pracovní špičky',
      'Travel Frequency': 'Četnost cestování',
      'Frequent Jetlag Period': 'Období častého jetlagu',
      'Bad Sleep Days Per Week': 'Dny se špatným spánkem týdně',
      'Weekly Auto Commute Hours': 'Hodiny autem týdně',
      'Weekly Flight Hours': 'Hodiny letadlem týdně',
      'Temporal Structures': 'Struktura týdne',
      'Specific High-Work Days': 'Náročné pracovní dny',
      'Specific Family Days': 'Rodinné a sociální dny',
      'Mandatory Rest Days': 'Povinné dny bez tréninku',
      'Athletic Track Available': 'Atletický ovál v okolí',
      'Hills Nearby': 'Kopce v okolí',
      'Treadmill / Trainer Access': 'Přístup k běžeckému pásu',
      'Safe Routes Nearby': 'Bezpečné trasy v okolí',
      'Sensitivities & Altitudes': 'Citlivost a nadmořská výška',
      'Seasonal Allergies': 'Sezónní alergie',
      'Residence Altitude (m)': 'Nadmořská výška bydliště (m)',
      'Race Altitude (m)': 'Nadmořská výška závodu (m)',
      'Preferences & Surface': 'Běžecké preference a povrch',
      'Trail Technical Difficulty': 'Technická náročnost trailu',
      'Fragile': 'Náchylný',
      'Ultra-tank': 'Vysoká odolnost',
      'Sprint Tolerance': 'Tolerance sprintů',
      'Downhill Tolerance': 'Tolerance běhu z kopce',
      'Strength Tolerance': 'Tolerance silového tréninku',
      'Race Condition Readiness': 'Připravenost na podmínky závodu',
      'Race in Rain Readiness': 'Připravenost na závod v dešti',
      'Race in Heat Readiness': 'Připravenost na závod v horku',
      'Race in Wind Readiness': 'Připravenost na závod ve větru',
      'Active / Past Injury Map': 'Mapa zranění a bolestí',
      'Ankle History': 'Historie kotníku',
      'Low-Back History': 'Historie beder a zad',
      'Hip History': 'Historie kyčlí',
      'Adherence & Willingness': 'Ochota cvičit a logovat',
      'Mobility Willingness': 'Ochota cvičit mobilitu',
      'Gym Aversion': 'Odpor k posilovně',
      'Data Logging Willingness': 'Ochota logovat data',
      'Sensor Willingness': 'Ochota nosit senzory',
      'Willingness to Cross-Train': 'Ochota k alternativnímu tréninku',
      'Dietary & Fasting Styles': 'Stravování a půsty',
      'Vegetarian Diet': 'Vegetariánská strava',
      'Religious Fasting': 'Náboženský půst',
      'GI Sensitivity': 'Zažívací citlivost',
      'Metabolic & Medical': 'Metabolický a zdravotní kontext',
      'Weight Trend': 'Trend tělesné hmotnosti',
      'Medication context': 'Užívané léky',
      'Blood Pressure context': 'Krevní tlak',
      'Hormonal & Gender Context': 'Hormonální kontext',
      'Menstrual Cycle Tracking': 'Sledování menstruačního cyklu',
      'Hormonal Context Notes': 'Hormonální poznámky',
      'Coaching Voice & Tone': 'Komunikace a tón trenéra',
      'Coaching Tone': 'Tón trenéra',
      'Instruction Length': 'Délka instrukcí',
      'Expertise Mode': 'Úroveň odbornosti',
      'Health vs Performance': 'Zdraví vs výkon',
      'Performance Motivation': 'Výkonová motivace',
      'Health Motivation': 'Zdravotní motivace',
      'Variety Need': 'Potřeba variability',
      'Race Psychology': 'Psychologie závodu',
      'Reaction to Failure': 'Reakce na neúspěch',
      'Training History & Goals': 'Historie tréninku a cíle',
      'Seasonal Goal A': 'Hlavní sezónní cíl A',
      'Seasonal Goal B': 'Sezónní cíl B',
      'Best Past Training Block': 'Nejlepší minulý tréninkový blok',
      'Worst Past Training Block': 'Nejslabší minulý tréninkový blok',
      'Home Gym Equipment': 'Domácí vybavení',
      'Select workout B to compare': 'Vybrat trénink B k porovnání',
      'Workout comparison': 'Porovnání tréninků',
      'Swap A ↔ B': 'Prohodit A ↔ B',
      'AVERAGE HR': 'PRŮMĚRNÝ TEP',
      'Incomplete HR data': 'Bez kompletních dat tepu',
      'EFFICIENCY (EF)': 'EFEKTIVITA (EF)',
      'Requires HR on both runs': 'Vyžaduje tep obou běhů',
      'SPLITS PER KILOMETER': 'SPLITY PO KILOMETRECH',
      'WORKOUT A': 'TRÉNINK A',
      'WORKOUT B': 'TRÉNINK B',
      'Search athletes': 'Hledat atlety',
      'Close': 'Zavřít',
      'Coach': 'Trenér',
      'Coach picks': 'Výběr trenéra',
      'Threshold Tempo': 'Tempový běh',
      'Aerobic Base': 'Aerobní báze',
      'Active recovery': 'Aktivní regenerace',
      'Coach rebuilt the week from your availability and data.':
          'Kouč přestavěl týden podle tvé dostupnosti a dat.',
      'Command Deck': 'Velitelský můstek',
      'Commitment loop reset.': 'Smyčka závazku resetována.',
      'Complete and close': 'Dokončit a zavřít',
      'Connect CGM layer': 'Připojit vrstvu CGM',
      'Connections are not enough. Decision quality is the goal.':
          'Propojení nestačí. Cílem je kvalita rozhodnutí.',
      'Content that knows when it matters.':
          'Obsah, který ví, kdy na něm záleží.',
      'Create a mission with its own target, social pressure, and consistency rule.':
          'Vytvoř misi s vlastním cílem, sociálním tlakem a pravidlem konzistence.',
      'Create custom habit': 'Vytvořit vlastní návyk',
      'Custom habits let you turn coaching process into product: sunlight, caffeine cutoff, protein feedings, rehab work, breathwork, or any repeatable behaviour that moves outcomes.':
          'Vlastní návyky ti umožní proměnit trenérský proces v produkt: sluneční světlo, poslední kofein dne, dávky bílkovin, rehabilitace, dechová cvičení nebo jakékoli opakovatelné chování, které hýbe výsledky.',
      'Customize': 'Přizpůsobit',
      'DEFAULT': 'VÝCHOZÍ',
      'Daily Tags And Notes': 'Denní štítky a poznámky',
      'Daily cockpit': 'Denní kokpit',
      'Daily context saved': 'Denní kontext uložen',
      'Daily recovery check-in': 'Denní kontrola regenerace',
      'Delete': 'Smazat',
      'Details': 'Podrobnosti',
      'Device Signal Command': 'Řízení signálů zařízení',
      'Doba opory na zemi': 'Doba opory na zemi',
      'Done': 'Hotovo',
      'Draft suggested ticket': 'Připravit navržený tiket',
      'Drafting should feel like a return-worthy game loop, not just a tiny control buried inside athletics.':
          'Draft má působit jako herní smyčka, ke které se chceš vracet, ne jako drobné ovládání zastrčené někde v atletice.',
      'EXCHANGES TIMING': 'ČASOVÁNÍ PŘEDÁVEK',
      'EXERGAMING & AUDIO ADVENTURE': 'EXERGAMING & AUDIO DOBRODRUŽSTVÍ',
      'Eat now': 'Sníst teď',
      'Edit': 'Upravit',
      'Edit card details': 'Upravit údaje karty',
      'Enter your result to auto-calculate Scientific 5-Zones.':
          'Zadej výsledek a vědeckých 5 zón se dopočítá automaticky.',
      'Estimated VDOT Score': 'Odhadované skóre VDOT',
      'Event Hub': 'Centrum událostí',
      'Execution runway': 'Prostor pro realizaci',
      'Export week to calendar': 'Exportovat týden do kalendáře',
      'FAN REACTION': 'REAKCE FANOUŠKŮ',
      'FEATURE POPULARITY (ACCESS COUNT)': 'OBLÍBENOST FUNKCÍ (POČET OTEVŘENÍ)',
      'FINISH & ATTACH': 'DOKONČIT A PŘIPOJIT',
      'FINISH PLANE (100.000m)': 'CÍLOVÁ ROVINA (100.000m)',
      'Fantasy Athletics': 'Fantasy atletika',
      'Featured lesson': 'Doporučená lekce',
      'First-week focus': 'Zaměření prvního týdne',
      'Fitness Cookbook': 'Fitness kuchařka',
      'Forecast Command': 'Velín předpovědi',
      'Forge a challenge': 'Vyhlásit výzvu',
      'Forms that turn into priority, not paperwork.':
          'Formuláře, které se mění v prioritu, ne v papírování.',
      'Formula: Max HR = 220 - Age is just an estimate. For accurate zones, do a max HR test.':
          'Vzorec: max. TF = 220 - věk je jen odhad. Pro přesné zóny si udělej test maximální TF.',
      'GPS Route & Elevation Tracker': 'Sledování trasy GPS a převýšení',
      'Glance first': 'Nejdřív přehled',
      'Glucose Command Center': 'Glukóza a metabolismus',
      'Glucose checkpoint added': 'Kontrolní bod glykémie přidán',
      'HEALTH SCORE': 'SKÓRE ZDRAVÍ',
      'HISTORICAL PROGRESS ESTIMATES': 'HISTORICKÉ ODHADY POKROKU',
      'HOTOVO': 'HOTOVO',
      'Habit completion': 'Plnění návyků',
      'Habits & Check-ins Command': 'Centrum návyků a check-inů',
      'Head Coach': 'Hlavní trenér',
      'Health Records Vault': 'Trezor zdravotních záznamů',
      'Healthy': 'V pořádku',
      'High': 'Vysoká',
      'Hydration': 'Hydratace',
      'Hydration liters': 'Hydratace v litrech',
      'INCOMING': 'PŘÍCHOZÍ',
      'INJURY RISK': 'RIZIKO ZRANĚNÍ',
      'Import route from file': 'Importovat trasu ze souboru',
      'Inspect feature popularity, live latency budgets, and health scores.':
          'Prohlédni si oblíbenost funkcí, aktuální rozpočty latence a skóre stavu.',
      'Install Health Connect': 'Nainstalovat Health Connect',
      'KOMPLET': 'KOMPLET',
      'Koupit': 'Koupit',
      'Koupit komplet': 'Koupit komplet',
      'L/R BALANC DOPADU': 'L/R ROVNOVÁHA DOPADU',
      'LIVE API TRACING BUFFER (CIRCULAR LOG)':
          'ŽIVÝ BUFFER TRASOVÁNÍ API (KRUHOVÝ LOG)',
      'LIVE LATENCY VS PERFORMANCE BUDGETS':
          'ŽIVÁ LATENCE VS. VÝKONNOSTNÍ LIMITY',
      'LOCKED': 'ZAMČENO',
      'Lab panel added to Health Records Vault':
          'Laboratorní panel přidán do trezoru zdravotních záznamů',
      'Launch forged challenge': 'Spustit vytvořenou výzvu',
      'Launch intake': 'Spustit vstupní dotazník',
      'Lesson board': 'Nástěnka lekcí',
      'Library connection': 'Propojení s knihovnou',
      'Live Glassmorphic Editor': 'Živý glassmorphic editor',
      'Live Race Companion': 'Živý průvodce závodem',
      'Log Glucose Value': 'Zaznamenat hodnotu glukózy',
      'Low': 'Nízká',
      'Manual glucose checkpoint added': 'Ruční záznam glukózy přidán',
      'Mark complete': 'Označit jako splněné',
      'Mark reviewed': 'Označit jako zkontrolované',
      'Meet signal board': 'Signální tabule závodu',
      'Mud and dirt splatters from tartan shoes accumulate dynamically in real time on the athlete uniform kit and skin. Heavy splattering indicates a wet, high-effort race.':
          'Bláto a nečistoty z tretr na tartanu se v reálném čase dynamicky nabalují na dres i kůži atleta. Silné zastříkání znamená mokrý závod odběhnutý naplno.',
      'NASAZENO': 'NASAZENO',
      'NOW': 'TEĎ',
      'Next best moves': 'Další nejlepší kroky',
      'No POST request traces captured in circular buffer yet.':
          'V kruhovém bufferu zatím nejsou zachycené žádné trasy POST požadavků.',
      'No background sync jobs registered yet.':
          'Zatím nejsou registrované žádné úlohy synchronizace na pozadí.',
      'No data': 'Žádná data',
      'No feature access events recorded yet.':
          'Zatím nebyly zaznamenány žádné události přístupu k funkcím.',
      'Not enough quality running data yet. VO2max is now estimated mainly from your strongest usable efforts, so easy recovery runs should not drag the value down as much.':
          'Zatím není dost kvalitních běžeckých dat. VO2max se teď odhaduje hlavně z tvých nejsilnějších použitelných výkonů, takže lehké regenerační běhy by hodnotu neměly stahovat dolů tak výrazně.',
      'Not just checkboxes. Each habit keeps a target, streak, and weekly consistency so execution is obvious at a glance.':
          'Nejsou to jen zaškrtávátka. Každý návyk si drží cíl, sérii a týdenní konzistenci, takže je plnění vidět na první pohled.',
      'Nutrition Lead': 'Vedoucí výživy',
      'OFFICIAL TV GRIT & WEAR TELEMETRY':
          'OFICIÁLNÍ TV TELEMETRIE HOUŽEVNATOSTI A OPOTŘEBENÍ',
      'OFFICIAL TV PHOTO FINISH TIMING':
          'OFICIÁLNÍ TV ČASOMÍRA S CÍLOVOU KAMEROU',
      'OUTGOING': 'ODCHOZÍ',
      'Open World Athletics profile': 'Otevřít profil World Athletics',
      'Open app settings': 'Otevřít nastavení aplikace',
      'Open resource': 'Otevřít zdroj',
      'Operating modes that make the next day executable.':
          'Provozní režimy, díky kterým je další den proveditelný.',
      'PAUSE': 'PAUZA',
      'PLACE': 'UMÍSTĚNÍ',
      'POSTGRES DATA METRICS': 'DATOVÉ METRIKY POSTGRES',
      'PRO': 'PRO',
      'PUSH LIVE ACTIVITY TO OS': 'ODESLAT LIVE ACTIVITY DO OS',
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
      'Post-workout': 'Po tréninku',
      'Pre-built logic for the days that usually go sideways.':
          'Připravená logika pro dny, které se obvykle zvrtnou.',
      'Pre-workout': 'Před tréninkem',
      'Preload the week before randomness writes it for you.':
          'Nachystej si týden dopředu, než ho za tebe napíše náhoda.',
      'Protect first': 'Nejdřív chránit',
      'Protein days': 'Proteinové dny',
      'Protocol Command': 'Řízení protokolu',
      'Protocol activated.': 'Protokol aktivován.',
      'Push payload': 'Synchronizovat widgety',
      'RECOMMENDED NEXT STEPS': 'DOPORUČENÉ DALŠÍ KROKY',
      'RECOVERY TREND': 'TREND REGENERACE',
      'RESUME': 'POKRAČOVAT',
      'REWARDS': 'ODMĚNY',
      'RIVALS': 'RIVALOVÉ',
      'RUNCYRA': 'RUNCYRA',
      'RUNCYRA PRO': 'RUNCYRA PRO',
      'RUNCYRA SPOTLIGHT': 'RUNCYRA SPOTLIGHT',
      'Raise an alert only when the data and context really justify it.':
          'Vyvolej upozornění jen tehdy, když to data a kontext skutečně ospravedlňují.',
      'Record route live with GPS': 'Zaznamenat trasu živě přes GPS',
      'Recovery Center': 'Centrum regenerace',
      'Recovery Dashboard': 'Přehled regenerace',
      'Recovery check-in saved.': 'Check-in regenerace uložen.',
      'Refresh signal map': 'Obnovit mapu signálů',
      'Remove': 'Odebrat',
      'Replaying API Request...': 'Přehrávám API požadavek...',
      'Reset commitment loop': 'Resetovat smyčku závazku',
      'Resource Vault Command': 'Řízení trezoru zdrojů',
      'Result copied to clipboard — paste anywhere to share!':
          'Výsledek zkopírován do schránky — vlož ho kamkoli a sdílej!',
      'Review Inbox Command': 'Zkontrolovat schránku',
      'Review health records': 'Projít zdravotní záznamy',
      'Riegel Race Predictions': 'Predikce závodů podle Riegela',
      'Route recorded successfully': 'Trasa byla úspěšně zaznamenána',
      'Runcyra PLUS': 'Runcyra PLUS',
      'Runcyra PRO': 'Runcyra PRO',
      'SAVE ROUTE': 'ULOŽIT TRASU',
      'SOIL MUD SPLATTER': 'BLÁTIVÉ CÁKANCE',
      'START': 'START',
      'START GPS TRACKING': 'SPUSTIT SLEDOVÁNÍ GPS',
      'SYNC RUN RESILIENCY RATIO': 'SYNCHRONIZOVAT POMĚR ODOLNOSTI BĚHU',
      'Save': 'Uložit',
      'Save changes': 'Uložit změny',
      'Save habit': 'Uložit návyk',
      'Save surface preset': 'Uložit předvolbu povrchu',
      'Scenario Planner': 'Plánovač scénářů',
      'Section': 'Sekce',
      'Send to calendar': 'Odeslat do kalendáře',
      'Set the direction once so the app can feel like a daily athlete system instead of a generic dashboard.':
          'Nastav směr jednou, aby aplikace působila jako denní systém pro atleta, ne jako obecný dashboard.',
      'Share': 'Sdílet',
      'Share athlete card': 'Sdílet kartu atleta',
      'Share customized PNG': 'Sdílet upravené PNG',
      'Simulate DB Outage (Degraded Mode)':
          'Simulovat výpadek DB (degradovaný režim)',
      'Sleep Command Center': 'Spánek a regenerace',
      'Sleep & Circadian Rhythm': 'Spánek a cirkadiánní rytmus',
      'Sleep Architecture': 'Architektura spánku',
      'Biomarkers & Lab Records': 'Biomarkery a laboratorní výsledky',
      'Health Records': 'Zdravotní záznamy',
      'Starter Lab Panels': 'Výchozí laboratorní panely',
      'Priority Biomarkers': 'Prioritní biomarkery',
      'Circadian Wake Anchor': 'Cirkadiánní kotva buzení',
      'Sleep Metrics': 'Metriky spánku',
      'Sleep Schedule': 'Rozvrh spánku',
      'Recovery Insights': 'Poznatky o regeneraci',
      'Smart Wake Flexibility': 'Flexibilita chytrého buzení',
      'Sponsor contract has ended — find a new deal!':
          'Smlouva se sponzorem skončila — najdi si nový kontrakt!',
      'Stable': 'Stabilní',
      'Start My Athlete System': 'Spustit můj atletický systém',
      'Story Export': 'Export do story',
      'Streak': 'Série',
      'Submit to review inbox': 'Odeslat do schránky ke kontrole',
      'Support signals': 'Podpůrné signály',
      'Surface payload bridge': 'Most dat pro widgety',
      'Surfaces that show the right thing first.':
          'Obrazovky, které ukážou to podstatné jako první.',
      'Swipe through the workouts the coach thinks matter most right now.':
          'Projeď si tréninky, které trenér teď považuje za nejdůležitější.',
      'Synchronizace Live Activity s OS...':
          'Synchronizace Live Activity s OS...',
      'TEAM RECORD': 'TÝMOVÝ REKORD',
      'TOTAL TIME': 'CELKOVÝ ČAS',
      'TYP DOPADU (VOLBA PRO SIMULACI):': 'TYP DOPADU (VOLBA PRO SIMULACI):',
      'Target': 'Cíl',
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
      'This command layer is intentionally short-form: the resource should be something you can actually use today, not something that lives in backlog guilt.':
          'Tahle velitelská vrstva je záměrně stručná: zdroj má být něco, co dnes opravdu použiješ, ne něco, co jen leží v backlogu a dělá ti výčitky.',
      'This hub is stronger than a normal badge page because it shows active runway, momentum, and the next unlock path across training, nutrition, and habits at the same time.':
          'Tenhle hub je silnější než běžná stránka s odznaky, protože zároveň ukazuje aktivní rezervu, momentum a další cestu k odemykání napříč tréninkem, výživou a návyky.',
      'This layer makes your app feel coached without paying for AI: daily control, weekly consistency, recovery friction, and behavioural follow-through in one place.':
          'Tahle vrstva dodá tvé aplikaci pocit trenérského vedení bez placení za AI: denní kontrola, týdenní konzistence, tření v regeneraci a dotažení chování na jednom místě.',
      'This screen turns raw health-store samples into recovery context, hidden load, and trend structure instead of isolated numbers.':
          'Tahle obrazovka mění surové vzorky z health store na kontext regenerace, skrytou zátěž a strukturu trendů místo izolovaných čísel.',
      'Time': 'Čas',
      'Timeline': 'Časová osa',
      'Today': 'Dnes',
      'Toggles client-side and server-side fallback resilience mechanisms.':
          'Přepíná záložní mechanismy odolnosti na straně klienta i serveru.',
      'Tracked meet lanes': 'Sledované dráhy na závodech',
      'Training rhythm': 'Rytmus tréninku',
      'UNUSED FEATURES (PRUNING OPPORTUNITIES)':
          'NEPOUŽÍVANÉ FUNKCE (PŘÍLEŽITOSTI K PROŘEZÁNÍ)',
      'Unfollow': 'Přestat sledovat',
      'Use this as a runway, not a second brain. The goal is to reduce friction before the race, not create more browsing.':
          'Ber to jako rozjezdovou dráhu, ne jako druhý mozek. Cílem je snížit tření před závodem, ne přidat další proklikávání.',
      'VE SLOTU': 'VE SLOTU',
      'SPUSTIT ŠTAFETU': 'SPUSTIT ŠTAFETU',
      'SPUSTIT VÍCEBOJ': 'SPUSTIT VÍCEBOJ',
      'Aktivní': 'Aktivní',
      'Neaktivní': 'Neaktivní',
      'Kapitán': 'Kapitán',
      'Sprinter': 'Sprinter',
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
      'View details': 'Zobrazit detaily',
      'WEEKLY BIOMETRICAL AURA CREATOR (WRAPPED)':
          'TÝDENNÍ TVŮRCE BIOMETRICKÉ AURY (WRAPPED)',
      'WELCOME BACK': 'VÍTEJ ZPÁTKY',
      'WORLD RECORD': 'SVĚTOVÝ REKORD',
      'Waiting for live HTTP requests to populate latency metrics...':
          'Čeká se na živé HTTP požadavky, které naplní metriky latence...',
      'Wake Anchor Time': 'Kotevní čas probuzení',
      'Wake first': 'Nejdřív se probudit',
      'Watch': 'Sledovat',
      'Weekly Autopilot': 'Týdenní autopilot',
      'Weekly OS': 'Týdenní OS',
      'Welcome to RUNCYRA': 'Vítej v RUNCYRA',
      'What happens next': 'Co bude dál',
      'Whole recipe': 'Celý recept',
      'Why the center says this': 'Proč to centrum říká',
      'Why this profile matters': 'Proč na tomhle profilu záleží',
      'Widget Studio': 'Studio widgetů',
      'Your adaptive dashboard': 'Tvůj adaptivní přehled',
      'Zone': 'Zóna',
      'days': 'dní',
      'min/km': 'min/km',
      'The Wake Anchor acts as a circadian rhythm stabilizer. By setting a fixed wake-up anchor, you align your body\'s biological clock, which stabilizes melatonin release, makes sleep onset easier, and increases sleep efficiency.':
          'Kotva probuzení stabilizuje cirkadiánní rytmus. Pevným časem vstávání srovnáš biologické hodiny, čímž ustálíš vyplavování melatoninu, snáz usneš a zvýšíš efektivitu spánku.',
      'You have the right to:\n\n• Access your personal data\n• Correct inaccurate data\n• Delete your account and data\n• Export your data in a portable format\n• Opt out of certain data collection\n\nTo exercise these rights, please contact us through the app.':
          'Máš právo:\n\n• Získat přístup ke svým osobním údajům\n• Opravit nepřesné údaje\n• Smazat svůj účet i data\n• Exportovat svá data v přenositelném formátu\n• Odmítnout některé shromažďování údajů\n\nPro uplatnění těchto práv nás kontaktuj přes aplikaci.',
      'Your data is stored securely using industry-standard encryption. We use AWS Serverless as our backend service provider, which maintains appropriate security certifications and protocols.\n\nYou can export or delete your data at any time through the app settings.':
          'Tvoje data jsou uložena bezpečně a šifrována podle běžných oborových standardů. Jako poskytovatele backendu používáme AWS Serverless, který drží odpovídající bezpečnostní certifikace a postupy.\n\nData můžeš kdykoli exportovat nebo smazat v nastavení aplikace.',
      'Here\'s what happened': 'Co se stalo',
      'This section hit a snag.\nTry again in a moment.':
          'Tuhle část se nepodařilo načíst.\nZkus to za chvíli znovu.',
      'To use certain features of the App, you may need to create an account. You are responsible for:\n\n• Maintaining the confidentiality of your login credentials\n• All activities that occur under your account\n• Notifying us immediately of any unauthorized use\n\nWe reserve the right to suspend or terminate accounts that violate these terms.':
          'K využití některých funkcí aplikace si možná budeš muset vytvořit účet. Odpovídáš za:\n\n• Utajení svých přihlašovacích údajů\n• Veškerou činnost pod svým účtem\n• Okamžité nahlášení neoprávněného použití\n\nVyhrazujeme si právo pozastavit nebo zrušit účty, které tyto podmínky porušují.',
      'Open the lab and health vault so recovery decisions can lean on longer-horizon biological context, not only today\'s live device signals.':
          'Otevři laboratoř a zdravotní trezor, ať se rozhodnutí o regeneraci opírají o delší biologický kontext, ne jen o dnešní živé signály ze zařízení.',
      'Today\'s operating habits': 'Dnešní provozní návyky',
      'Save today\'s check-in': 'Uložit dnešní check-in',
      'We collect information you provide directly to us, such as:\n\n• Account information (name, email, profile picture)\n• Training data (activities, routes, heart rate, pace, elevation)\n• Equipment information (shoes, bikes)\n• Personal records and achievements\n\nWe also collect data from connected services like Strava, including your activities and performance metrics.':
          'Shromažďujeme údaje, které nám poskytneš přímo, například:\n\n• Údaje o účtu (jméno, e-mail, profilový obrázek)\n• Tréninková data (aktivity, trasy, tepová frekvence, tempo, převýšení)\n• Údaje o vybavení (boty, kola)\n• Osobní rekordy a úspěchy\n\nData získáváme také z propojených služeb, jako je Strava, včetně tvých aktivit a výkonnostních metrik.',
      'We use the information we collect to:\n\n• Provide, maintain, and improve our services\n• Track your training progress and performance\n• Calculate training zones, streaks, and achievements\n• Sync data with connected third-party services\n• Send you notifications about your training\n• Ensure data accuracy and security':
          'Shromážděné údaje používáme k tomu, abychom:\n\n• Poskytovali, udržovali a zlepšovali naše služby\n• Sledovali tvůj tréninkový pokrok a výkon\n• Počítali tréninkové zóny, série a úspěchy\n• Synchronizovali data s propojenými službami třetích stran\n• Posílali ti oznámení o tréninku\n• Zajistili přesnost a bezpečnost dat',
      'The App provides fitness tracking and analytics tools. While we strive to ensure data accuracy, we cannot guarantee the precision of all measurements (heart rate, pace, distance, elevation, etc.). Use the data as a reference tool, not as medical or professional advice.\n\nConsult with qualified professionals for training programs, health assessments, or any medical concerns.':
          'Aplikace poskytuje nástroje pro sledování kondice a analytiku. I když usilujeme o přesnost dat, nemůžeme zaručit přesnost všech měření (tepová frekvence, tempo, vzdálenost, převýšení atd.). Ber data jako referenci, ne jako lékařskou nebo odbornou radu.\n\nOhledně tréninkových plánů, zdravotních vyšetření nebo jakýchkoli zdravotních potíží se poraď s kvalifikovanými odborníky.',
      'You agree to use the App only for lawful purposes and in accordance with these Terms. You shall not:\n\n• Use the App in any way that violates applicable laws\n• Attempt to gain unauthorized access to any systems\n• Interfere with or disrupt the App or servers\n• Transmit any harmful code or malicious content\n• Impersonate any person or entity':
          'Zavazuješ se používat aplikaci pouze k zákonným účelům a v souladu s těmito podmínkami. Nesmíš:\n\n• Používat aplikaci způsobem, který porušuje platné zákony\n• Pokoušet se o neoprávněný přístup k jakýmkoli systémům\n• Zasahovat do aplikace či serverů nebo narušovat jejich chod\n• Šířit škodlivý kód nebo závadný obsah\n• Vydávat se za jinou osobu či subjekt',
      'Apply & Replan': 'Použít a přeplánovat',
      'Calculate': 'Spočítat',
      'Coaching Profile & Context': 'Trenérský profil a kontext',
      'Coaching Profile updated & synced. Plan is recalculating!':
          'Trenérský profil byl uložen a synchronizován. Plán se přepočítává!',
      'Edit Pace Zones': 'Upravit tempové zóny',
      'FINISHED': 'DOKONČENO',
      'Max (slower)': 'Max (pomalejší)',
      'Min (faster)': 'Min (rychlejší)',
      'No matching actions or screens found.':
          'Žádné odpovídající akce ani obrazovky.',
      'Pinned screen to top': 'Obrazovka připnuta nahoru',
      'Recent activity data is loading...': 'Načítám poslední aktivity...',
      'Search...': 'Hledat...',
      'System Health & Diagnostics': 'Stav systému a diagnostika',
      'Training zones': 'Tréninkové zóny',
      'Unpinned screen': 'Obrazovka odepnuta',
      // Interpolated templates: trWith / trPlural placeholders, not
      // Dart interpolation — see TranslatableString.trWith.
      'Add to {meal}': 'Přidat do: {meal}',
      'Add {discipline} Record': 'Přidat rekord: {discipline}',
      'Combo: x{count}': 'Kombo: x{count}',
      'Contains {discipline}': 'Obsahuje {discipline}',
      'Creator export failed: {error}': 'Export tvůrce selhal: {error}',
      'Current: {phase}': 'Aktuální fáze: {phase}',
      'Decision for {date}. The coach is combining training data with your readiness check-in.':
          'Rozhodnutí pro {date}. Trenér kombinuje tréninková data s tvým check-inem připravenosti.',
      'Delete "{performance}" from {discipline}?':
          'Smazat „{performance}“ z disciplíny {discipline}?',
      'Edit {discipline} Record': 'Upravit rekord: {discipline}',
      'Edit {food}': 'Upravit {food}',
      'Google sign-in failed: {error}':
          'Přihlášení přes Google selhalo: {error}',
      'Import failed: {error}': 'Import selhal: {error}',
      'Imported {n} activity|Imported {n} activities|Imported {n} activities':
          'Importována {n} aktivita|Importovány {n} aktivity|Importováno {n} aktivit',
      'Last sync error: {error}': 'Chyba poslední synchronizace: {error}',
      'Low {low}%  •  Moderate {moderate}%  •  High {high}%':
          'Nízká {low}%  •  Střední {moderate}%  •  Vysoká {high}%',
      'Most neglected right now: {discipline}.':
          'Nejvíc zanedbaná právě teď: {discipline}.',
      'New {imported} • Replaced {replaced} • Upgraded {upgraded} • Removed {removed}':
          'Nových {imported} • Nahrazeno {replaced} • Vylepšeno {upgraded} • Odstraněno {removed}',
      'Nutrients per {amount}{unit}': 'Živiny na {amount}{unit}',
      'Open conquest map • {reset}': 'Otevřít mapu dobývání • {reset}',
      'Quick add as {category} even if the exact database item is missing.':
          'Rychle přidej jako {category}, i když přesná položka v databázi chybí.',
      'Scanned item looks like {scanned}, but you are in {category}.':
          'Naskenovaná položka vypadá jako {scanned}, ale jsi v kategorii {category}.',
      'Show only matches for: {discipline}':
          'Zobrazit jen závody pro: {discipline}',
      'Story export failed: {error}': 'Export story se nepovedl: {error}',
      'Success: {definition}': 'Úspěch: {definition}',
      'Sync done: {imported} new, {replaced} replaced, {upgraded} upgraded, {skipped} skipped, {duplicates} duplicates removed.':
          'Synchronizace hotová: {imported} nových, {replaced} nahrazených, {upgraded} vylepšených, {skipped} přeskočených, {duplicates} odstraněných duplicit.',
      'Sync failed: {error}': 'Synchronizace se nepovedla: {error}',
      'TOP RESULTS: {discipline}': 'NEJLEPŠÍ VÝSLEDKY: {discipline}',
      'This estimate watches the activities you already have and every new one you add, but it currently needs steady running sessions with distance and time to calculate a reliable VO2max trend. Filtered activities in view: {count}.':
          'Tento odhad sleduje aktivity, které už máš, i každou novou, kterou přidáš, ale zatím potřebuje pravidelné běžecké tréninky se vzdáleností a časem, aby spočítal spolehlivý trend VO2max. Filtrované aktivity v zobrazení: {count}.',
      'Trap: {trap}': 'Past: {trap}',
      'Travel days before race: {days}': 'Dny cestování před závodem: {days}',
      '{athlete} already has enough live proof to turn progress into social output.':
          '{athlete} už má dost živých důkazů, aby se pokrok proměnil v obsah na sítě.',
      '{athlete} is one of the live names shaping the {discipline} story right now. This is exactly the kind of athletics signal worth tracking and sharing.':
          '{athlete} patří mezi jména, která právě teď utvářejí příběh disciplíny {discipline}. Přesně takový atletický signál stojí za to sledovat a sdílet.',
      '{athlete} owns the current spotlight lead with {mark} from {venue}. Reopening this board should feel like checking a live athletics cover, not a static table.':
          '{athlete} vede aktuální žebříček výkonem {mark} ({venue}). Otevřít tuhle tabulku má působit jako živá atletická titulka, ne statický seznam.',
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
      '{n} session|{n} sessions|{n} sessions':
          '{n} trénink|{n} tréninky|{n} tréninků',
      '{n} tracked athlete|{n} tracked athletes|{n} tracked athletes':
          '{n} sledovaný atlet|{n} sledovaní atleti|{n} sledovaných atletů',
      '{title} • {current}/{target} • {participants} athletes':
          '{title} • {current}/{target} • {participants} atletů',
      '{venue} • {surface} • travel {days} d':
          '{venue} • {surface} • cesta {days} d',
      '{zone} held {percentage}% of the session.':
          'Na zónu {zone} připadá {percentage}% tréninku.',
      'A deeper read of your last {n} day.|A deeper read of your last {n} days.|A deeper read of your last {n} days.':
          'Hlubší pohled na tvůj poslední {n} den.|Hlubší pohled na tvé poslední {n} dny.|Hlubší pohled na tvých posledních {n} dní.',
      'Add your own context for {day}.{month}.{year} so score changes make more sense later.':
          'Přidej si vlastní kontext k datu {day}.{month}.{year}, ať pozdější změny skóre dávají větší smysl.',
      'COLLECTION {name}': 'KOLEKCE {name}',
      'Exchange {leg} / {total}': 'Předávka {leg} / {total}',
      'GPS Route Attached: {distance} km, +{elevation} m elevation gain!':
          'GPS trasa přiložena: {distance} km, +{elevation} m převýšení!',
      'GPS Route Attached: {distance} mi, +{elevation} ft elevation gain!':
          'GPS trasa přiložena: {distance} mi, +{elevation} ft převýšení!',
      'Latest {latest} • best window {window}':
          'Poslední {latest} • nejlepší rozmezí {window}',
      'Official timing cross-validation verified place {place} at exactly {time} seconds.':
          'Kontrola oficiální časomíry potvrdila {place}. místo v čase přesně {time} sekundy.',
      'Still missing: {signals}': 'Stále chybí: {signals}',
      'Target count: {count}': 'Cílový počet: {count}',
      'VIRAL MOMENT: {reason}': 'VIRÁLNÍ MOMENT: {reason}',
      'Vulnerability: {risk}%': 'Zranitelnost: {risk}%',
      '{challenge} claimed! +{xp} XP  +{coins}🪙':
          '{challenge} vyzvednuto! +{xp} XP  +{coins}🪙',
      '{minutes} min • {kcal} kcal • {protein} g protein':
          '{minutes} min • {kcal} kcal • {protein} g bílkovin',
      '{n} export|{n} exports|{n} exports':
          '{n} export|{n} exporty|{n} exportů',
      '{n} min|{n} mins|{n} mins': '{n} min|{n} min|{n} min',
      '{n} recent session is currently feeding this academy state.|{n} recent sessions are currently feeding this academy state.|{n} recent sessions are currently feeding this academy state.':
          '{n} nedávný trénink právě utváří stav akademie.|{n} nedávné tréninky právě utvářejí stav akademie.|{n} nedávných tréninků právě utváří stav akademie.',
      '{percent}% to goal': '{percent}% k cíli',
      '{ranks} · {slots} ve slotech': '{ranks} · {slots} ve slotech',
      '{state} recovery state': 'Stav regenerace: {state}',
      '{tier} tier · Based on your best personal record ({distance}m in {time})':
          'Úroveň {tier} · podle tvého nejlepšího osobního rekordu ({distance} m za {time})',
      '{unlocked} OF {total} UNLOCKED': '{unlocked} Z {total} ODEMČENO',
      'Level {from} to level {to}': 'Z úrovně {from} na úroveň {to}',
      'Lane {lane}': 'Dráha {lane}',
      'Prestige {prestige}': 'Prestiž {prestige}',
      'Gap: {gap}': 'Mezera: {gap}',
      'Server Time: {time}': 'Čas serveru: {time}',
      'Week {week}': 'Týden {week}',
      '{source} • {count} biomarkers': '{source} • biomarkery: {count}',
      '{count} IN BUFFER': '{count} V BUFFERU',
      '{n} Kudos|{n} Kudos|{n} Kudos': '{n} pochvala|{n} pochvaly|{n} pochval',
      '{count} quality runs contributed to this estimate in {range}. The model now leans on your best recent valid efforts, so rebuilding fitness after a break should look more like a controlled rise instead of being flattened by easy days.':
          'Počet kvalitních běhů, které přispěly k tomuto odhadu ({range}): {count}. Model se teď opírá o tvé nejlepší nedávné platné výkony, takže návrat do formy po pauze by měl vypadat spíš jako řízený vzestup, místo aby ho srážely lehké dny.',
      'Why now: {reason}': 'Proč právě teď: {reason}',
      'Week {week} · {round} · {event}': 'Týden {week} · {round} · {event}',
      'Load: {load}%': 'Zátěž: {load}%',
      'Time: {time}': 'Čas: {time}',
      '{n} Comment|{n} Comments|{n} Comments':
          '{n} komentář|{n} komentáře|{n} komentářů',
      'Export failed: {error}': 'Export se nepovedl: {error}',
      'Athlete card export failed: {error}':
          'Export karty atleta selhal: {error}',
      'COACH — {phase}': 'TRENÉR — {phase}',
      'Error saving configuration: {error}':
          'Chyba při ukládání konfigurace: {error}',
      'Time Saved: -{seconds}s': 'Ušetřený čas: -{seconds}s',
      '{delta} fans': '{delta} fanoušků',
      'Recommended: {type}': 'Doporučeno: {type}',
      'Exchange {number}': 'Předávka {number}',
      'Wind {wind}': 'Vítr {wind}',
      'Energy: {energy}%': 'Energie: {energy}%',
      '{n} call|{n} calls|{n} calls': '{n} volání|{n} volání|{n} volání',
      '{n} pt|{n} pts|{n} pts': '{n} bod|{n} body|{n} bodů',
      'Unlocked {date}': 'Odemčeno {date}',
      'Next unlock: {title}': 'Další odemčení: {title}',
      '{event} · Week {week}': '{event} · týden {week}',
      'SEASON {season}': 'SEZÓNA {season}',
      '{window} · {count} participants': '{window} · účastníků: {count}',
      'Flow {level}/4': 'Intenzita {level}/4',
      'Failed to set degradation simulation: {error}':
          'Nastavení simulace degradace selhalo: {error}',
      '{n} module|{n} modules|{n} modules': '{n} modul|{n} moduly|{n} modulů',
      'START SEASON {season}': 'SPUSTIT SEZÓNU {season}',
      'Use "{query}"': 'Použít "{query}"',
      'Target: {value}': 'Cíl: {value}',
      'Cycle log updated: {symptom}': 'Záznam cyklu aktualizován: {symptom}',
      'REPLAY RESULT: {code}': 'VÝSLEDEK OPAKOVÁNÍ: {code}',
      'SEASON {season} CALENDAR': 'KALENDÁŘ SEZÓNY {season}',
      'Injury: {status} — performance penalty applies':
          'Zranění: {status} — platí postih k výkonu',
      'Participants: {count}': 'Účastníci: {count}',
      'Replay failed: {error}': 'Přehrání selhalo: {error}',
      'fresh venue': 'čerstvý mítink',
      'latest mark': 'poslední výkon',
      'hot country': 'horká země',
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
      'OPTIMAL CLIMATE': 'OPTIMÁLNÍ KLIMA',
      'RACE TACTICS & GHOST RUNNER': 'TAKTIKA ZÁVODU & GHOST RUNNER',
      'Close tactics': 'Zavřít taktiku',
      'TARGET TIME': 'CÍLOVÝ ČAS',
      'Easy Recovery': 'Lehká regenerace',
      'Tempo Session': 'Tempový trénink',
      'Active days': 'Aktivní dny',
      'Select activities': 'Vyberte aktivity',
      'Import {n} activities': 'Importovat {n} aktivit',
      'Voice Input': 'Hlasový vstup',
      'Processing...': 'Zpracovávám...',
      'Write a message...': 'Napište zprávu...',
      'Total Distance': 'Celková vzdálenost',
      'Open streaks': 'Otevřít série',
      'Weekly guardrails': 'Týdenní mantinely',
      'Open overlay studio': 'Otevřít overlay studio',
      'Sharing...': 'Sdílím...',
      'Generate a clean shareable story card from this activity in seconds.':
          'Vygeneruj čistou sdílitelnou story kartu z této aktivity během pár sekund.',
      'Ideal for a PB run, race result, long run, or clean comeback post.':
          'Ideální pro osobní rekord, výsledek závodu, dlouhý běh nebo čistý comeback post.',
      'None': 'Nic',
      'Unmatched gear ID': 'Nepřiřazené ID vybavení',
      'Select gear': 'Vybrat vybavení',
      'Gear updated': 'Vybavení aktualizováno',
      'Session timeout': 'Časový limit relace',
      'Auto-lock timeout after inactivity':
          'Automatické uzamčení po nečinnosti',
      'Session expiring soon': 'Relace brzy vyprší',
      'Your session will lock soon due to inactivity.':
          'Vaše relace se brzy uzamkne kvůli nečinnosti.',
      'Extend session': 'Prodloužit relaci',
      'Disable timeout': 'Vypnout limit',
      'Undo': 'Vrátit zpět',
      'Delete meal?': 'Smazat jídlo?',
      'Delete race event?': 'Smazat závod?',
      'Reset commitment loop?': 'Resetovat smyčku závazku?',
      'Remove follower?': 'Odebrat sledujícího?',
      'Disconnect CGM?': 'Odpojit CGM senzor?',
      'Clear active protocol?': 'Vymazat aktivní protokol?',
      'Delete privacy zone?': 'Smazat zónu soukromí?',
      'Remove hydration entry?': 'Odebrat záznam hydratace?',
      'Exercise removed': 'Cvik odebrán',
      'Day removed': 'Den odebrán',
      'Route removed': 'Trasa odebrána',
      'Delete preset?': 'Smazat předvolbu?',
      'Voice Coach Volume': 'Hlasitost hlasového kouče',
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
      'Olympic Starter Pack ⚡️': 'Olympijský Starter Pack ⚡️',
      'Exclusive bundle for a rocket start and streak protection.':
          'Exkluzivní balíček pro raketový start a ochranu tvé běžecké série.',
      'Diamonds': 'Diamantů',
      'Energy EC': 'Energy EC',
      'Streak Shield': 'Mrazák série',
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
      'Send support email to {email}': 'Odeslat e-mail podpoře na {email}',
      'Fan': 'Fanoušek',
      'Live Beacon is unavailable in offline mode.':
          'Live Beacon není dostupný v offline režimu.',
      'Track my live workout ({athlete}) on RunCyra Live Beacon: {url}':
          'Sleduj můj živý trénink ({athlete}) na RunCyra Live Beacon: {url}',
      'Give me a tough challenge!': 'Dej mi těžkou výzvu!',
      'How do I push through fatigue?': 'Jak překonám únavu?',
      'Why run block starts?': 'Proč běžet block starts?',
      'How should I breathe today?': 'Jak dnes správně dýchat?',
      'How to calm my mind before a race?': 'Jak zklidnit mysl před závodem?',
      'What to do for calf tightness?': 'Co dělat při bolesti lýtka?',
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
      'Signing out clears local data from this device after syncing your profile, plans, and settings. Device-only encrypted records (raw GPS routes, health/clinical logs, workouts, and nutrition logs) are not uploaded to cloud backup and will be removed.':
          'Odhlášení vymaže lokální data ze zařízení po synchronizaci profilu, plánů a nastavení. Šifrované záznamy uložené pouze v zařízení (surové GPS trasy, zdravotní záznamy, tréninky a jídelníček) se do cloudové zálohy nenahrávají a budou odstraněny.',
      'Cloud backup incomplete': 'Cloudová záloha nebyla dokončena',
      'Cloud sync could not finish (Offline Mode or unavailable connection). Signing out now will permanently erase unsynced local data on this device.':
          'Cloudovou zálohu se nepodařilo dokončit (Offline režim nebo chybí připojení). Odhlášením nyní trvale smažete nesynchronizovaná lokální data na tomto zařízení.',
      'Sign out & erase local data': 'Odhlásit se a vymazat lokální data',
      'Delete account & data?': 'Smazat účet a data?',
      'This action is irreversible. All your data, activities, training plans, and settings will be permanently deleted.':
          'Tato akce je nevratná. Všechna vaše data, aktivity, tréninkové plány a nastavení budou trvale odstraněny.',
      'DELETE EVERYTHING': 'SMAZAT VŠE',
      'Confirm your identity to permanently delete your account':
          'Potvrďte svoji identitu pro trvalé smazání účtu',
      'unknown error': 'neznámá chyba',
      'Cloud data deletion failed': 'Smazání cloudových dat selhalo',
      'Could not permanently delete remote data ({reason}). Local data was kept so you do not lose access without complete removal. Check your connection and try again.':
          'Nepodařilo se trvale odstranit vzdálená data ({reason}). Lokální data nebyla smazána, abyste o přístup nepřišli bez úplného odstranění účtu. Zkontrolujte připojení a zkuste akci znovu.',
      'Your account and data have been permanently deleted.':
          'Váš účet a data byly trvale smazány.',
      'Deletion error: {error}': 'Chyba při mazání: {error}',
      'Could not read the selected file.':
          'Vybraný soubor se nepodařilo načíst.',
      'Restore data from backup?': 'Obnovit data ze zálohy?',
      'Profile: {name}': 'Profil: {name}',
      'Workouts: {count}': 'Tréninky: {count}',
      'Equipment (shoes): {count}': 'Vybavení (boty): {count}',
      'Nutrition & goals: {count}': 'Výživa a cíle: {count}',
      'GDPR consents: {count}': 'Souhlasy GDPR: {count}',
      'Existing data will be kept — only missing records will be added.':
          'Stávající data zůstanou zachována — přidají se pouze chybějící záznamy.',
      ' (skipped duplicates: {count})': ' (přeskočeno duplicit: {count})',
      'Restored: {sessions} workouts, {equipment} equipment, {nutrition} nutrition{duplicates}':
          'Obnoveno: {sessions} tréninků, {equipment} vybavení, {nutrition} výživa{duplicates}',
      'Confirm your identity to export sensitive data':
          'Potvrďte svoji identitu pro export citlivých dat',
      'Export of personal data under GDPR Article 20 (Right to data portability).':
          'Export osobních údajů v souladu s článkem 20 GDPR (Právo na přenositelnost údajů).',
      'Data export error: {error}': 'Chyba při exportu dat: {error}',
      'Privacy & Data': 'Soukromí & Data',
      'Data processing consent': 'Souhlas se zpracováním dat',
      'Activity tracking': 'Sledování aktivit',
      'GPS routes, distance, pace — required for core app features':
          'GPS trasy, vzdálenost, tempo — nutné pro základní funkce aplikace',
      'Health metrics': 'Zdravotní metriky',
      'Heart rate, HRV, sleep and steps from Apple Health':
          'Tep, HRV, spánek a kroky z Apple Health',
      'Heart rate, HRV, sleep and steps from Health Connect':
          'Tep, HRV, spánek a kroky z Health Connect',
      'Meals, barcode scans, daily intake':
          'Jídla, skeny čárových kódů, denní příjem',
      'Sensitive health data': 'Citlivé zdravotní údaje',
      'Body weight, menstrual cycle, biomarkers':
          'Tělesná hmotnost, menstruační cyklus, biomarkery',
      'AI personalization': 'AI personalizace',
      'Behavioral data for AI training coach':
          'Behaviorální data pro tréninkový AI kouč',
      'Analytics': 'Analytika',
      'Anonymous feature usage data (no PII)':
          'Anonymní data o používání funkcí (žádné PII)',
      'GDPR Rights': 'Práva dle GDPR',
      'Export my data': 'Exportovat moje data',
      'Download a JSON file with your activities, nutrition, goals, and profile (Art. 20)':
          'Stáhnout JSON soubor s vašimi aktivitami, nutricí, cíli a profilem (čl. 20)',
      'Restoring backup...': 'Obnovuji zálohu...',
      'Restore data from backup': 'Obnovit data ze zálohy',
      'Upload a JSON backup to restore missing workouts, goals, and gear':
          'Nahrát JSON zálohu a doplnit chybějící tréninky, cíle i výbavu',
      'Delete account & all data': 'Smazat účet a všechna data',
      'Irreversible — immediately deletes everything (GDPR Art. 17)':
          'Nevratné — okamžitě odstraní vše (čl. 17 GDPR)',
      'You have been signed out.': 'Byli jste úspěšně odhlášeni.',
      'Cloud sync completed successfully.':
          'Cloudová synchronizace proběhla úspěšně.',
      'Backup skipped: {reason}': 'Záloha byla přeskočena: {reason}',
      'no changes': 'žádné změny',
      'Restore data from cloud?': 'Obnovit data z cloudu?',
      'Downloads your synced profile, training plans, and settings from cloud backup. Device-only encrypted workouts, GPS routes, and health/nutrition logs are not included.':
          'Stáhne synchronizovaný profil, tréninkové plány a nastavení z cloudové zálohy. Šifrované tréninky, GPS trasy a zdravotní či nutriční záznamy uložené jen v zařízení nejsou součástí zálohy.',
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
      'Google account': 'Google účet',
      'Backup error': 'Chyba zálohy',
      'Sync pending': 'Čeká na sync',
      'Backup active': 'Záloha aktivní',
      'Cloud unavailable': 'Cloud nedostupný',
      '[Vacation: -30% volume]': '[Dovolená: -30 % objemu]',
      '[Taper: pre-race freshness]': '[Taper: svěžest před závodem]',
      'Rest': 'Klid',
      '+60 g complex carbs before training.':
          '+60 g komplexních sacharidů před tréninkem.',
      'Heavy legs from strength training ({pct}%)':
          'Těžké nohy z posilovny ({pct} %)',
      "Swap today's {workout} for a 35–45 min easy Z2 jog and move quality to tomorrow.":
          'Vyměň dnešní {workout} za 35–45 min lehký Z2 klus a kvalitu posuň na zítra.',
      'Prioritize 2.1 g/kg protein and magnesium for recovery.':
          'Prioritizuj 2.1 g/kg bílkovin a hořčík na regeneraci.',
      'Low morning readiness ({score}%)': 'Nízká ranní readiness ({score} %)',
      "HRV and sleep indicate fatigue — lower today's intensity to easy Z2.":
          'HRV a spánek ukazují únavu — sniž dnešní intenzitu na volné tempo Z2.',
      'Focus on electrolyte hydration and an early bedtime.':
          'Zaměř se na hydrataci s elektrolyty a brzký spánek.',
      'Green wave ({score}% readiness)': 'Zelená vlna ({score} % readiness)',
      'Legs are fresh and recovery is peak — ideal day for target paces or a PR.':
          'Nohy jsou čerstvé a regenerace špičková — ideální den pro cílová tempa nebo PR.',
      'Top up fast carbs 60–90 min before your session.':
          'Doplň rychlé sacharidy 60–90 min před výkonem.',
      'Plan is running on optimal track': 'Plán běží podle optimálního scénáře',
      'Strength load, sleep, and energy intake are in balance.':
          'Zátěž ze síly, spánek i energetický příjem jsou v rovnováze.',
      "Standard sports macros matched to today's workout.":
          'Standardní sportovní makra podle dnešního tréninku.',
      'Cancel wager & refund XP': 'Zrušit sázku a vrátit XP',
      'SOLO WEEKLY TARGET': 'SOLO TÝDENNÍ CÍL',
      'DIVISION STANDINGS ({count} RUNNERS)':
          'DIVIZNÍ ŽEBŘÍČEK ({count} BĚŽCŮ)',
      'Earn {xp} XP to promote': 'Získej {xp} XP k postupu',
      'TOP 5 promote': 'TOP 5 postupuje',
      'CONNECTED': 'PŘIPOJENO',
      'NOT CONNECTED': 'NEPŘIPOJENO',
      'Paired': 'Spárováno',
      'Export .FIT': 'Export .FIT',
      'WATCHES & WEARABLES': 'HODINKY & WEARABLES',
      "Today's open run": 'Dnešní volný běh',
      'Export pace and zones to watch': 'Exportovat tempo a zóny do hodinek',
      'Cloud sync is not configured in this build.':
          'Cloudová synchronizace není v tomto sestavení nastavena.',
      'Profile, plans, and settings are encrypted in the cloud. Workouts, GPS routes, and health/nutrition logs stay device-only.':
          'Profil, plány a nastavení jsou šifrovány v cloudu. Tréninky, GPS trasy a zdravotní/výživové záznamy zůstávají jen v zařízení.',
      'Upload profile, plans, and settings to cloud':
          'Nahrát profil, plány a nastavení do cloudu',
      'Download profile, plans, and settings from cloud':
          'Stáhnout profil, plány a nastavení z cloudu',
      'Sign in to sync your profile, training plans, and settings. Workouts, GPS routes, and health/nutrition logs remain device-only.':
          'Přihlaste se pro synchronizaci profilu, tréninkových plánů a nastavení. Tréninky, GPS trasy a zdravotní/výživové záznamy zůstávají jen v zařízení.',
      'Sign in with Google or Apple to keep your athlete profile, plans, and preferences synced across devices.':
          'Přihlaste se přes Google nebo Apple, aby byl váš profil sportovce, plány a předvolby synchronizované mezi zařízeními.',
      'Sync now': 'Synchronizovat nyní',
      'Restore from backup': 'Obnovit data ze zálohy',
      'Cloud backup details': 'Podrobnosti cloudové zálohy',
      'View': 'Zobrazit',
      'Delete account and personal data': 'Smazat účet a osobní data',
      'Irreversible deletion of account and all data under Apple & GDPR rules':
          'Nevratné odstranění účtu a všech dat dle pravidel Apple a GDPR',
      'CLOUD BACKUP & SYNC': 'CLOUD ZÁLOHA A SYNCHRONIZACE',
      'Back up your athlete profile': 'Zálohujte svůj atletický profil',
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
      'PLUS MEMBERSHIP ACTIVE': 'ČLENSTVÍ PLUS AKTIVNÍ',
      'RUNCYRA PLUS': 'RUNCYRA PLUS',
      'Ad-free experience & 2x XP boost active':
          'Prostředí bez reklam a 2× XP boost aktivní',
      'Upgrade to PRO or ELITE for boutique discounts and recurring rewards.':
          'Přejděte na PRO nebo ELITE pro slevy v butiku a pravidelné odměny.',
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
      'BIOMETRICS': 'BIOMETRIKA',
      'RECOVERY': 'REGENERACE',
      'SPEED': 'RYCHLOST',
      'WEIGHT': 'HMOTNOST',
      'EQUIP': 'NASADIT',
      'Speed: {speed}': 'Rychlost: {speed}',
      'Speed': 'Rychlost',
      'Endurance': 'Vytrvalost',
      'Strength': 'Síla',
      'Technique': 'Technika',
      'Mental': 'Mentální',
      'Energy': 'Energie',
      'Morale': 'Morálka',
      'RACE': 'ZÁVOD',
      'Calendar': 'Kalendář',
      'Sponsor': 'Sponzor',
      'Achievements': 'Úspěchy',
      'Daily Challenges': 'Denní výzvy',
      '1st': '1.',
      '2nd': '2.',
      '3rd': '3.',
      'Gym': 'Posilovna',
      'Sprint Intervals': 'Sprintové intervaly',
      'Tempo Run': 'Tempový běh',
      'Weights & Gym': 'Silový trénink & posilovna',
      'Technique Drills': 'Technická cvičení',
      'Yesterday': 'Včera',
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
      '110m Hurdles': '110 m překážek',
      'Discus Throw': 'Hod diskem',
      'Pole Vault': 'Skok o tyči',
      'Javelin Throw': 'Hod oštěpem',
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
      'Elevation Gain': 'Nastoupané metry',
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
      'Cybernetic Wolves': 'Kybernetičtí Vlci',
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
      'No achievements found': 'Nebyly nalezeny žádné úspěchy',
      'Race and complete training sessions to unlock honors and awards.':
          'Závoďte a dokončujte tréninky k odemykání čestných ocenění.',
      'DONE': 'HOTOVO',
      'Recover Clinic': 'Regenerační klinika',
      'Cadence Tunnel': 'Rytmický tunel',
      'Guild Fortress': 'Cechovní pevnost',
      'Meets': 'Mítinky',
      'Simulate Meet': 'Simulovat mítink',
      'Prize Purse': 'Finanční odměny',
      'Points Table': 'Tabulka bodů',
      'Diamond League Champion': 'Šampion Diamantové ligy',
      'Congratulations! You won the Diamond Trophy.':
          'Gratulace! Vyhrál jsi Diamantovou trofej.',
      'Finish: {place} ({pts} pts, {prize})':
          'Cíl: {place} ({pts} b., {prize})',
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
      'Settings & Connected Services': 'Nastavení a propojené služby',
      '{years} yrs': '{years} let',
      'Change profile photo': 'Změnit profilovou fotku',
      'Edit name': 'Upravit jméno',
      'Profile settings': 'Nastavení profilu',
      'Followers': 'Sledujících',
      'Search settings...': 'Hledat v nastavení...',
      'Clear filter': 'Vymazat filtr',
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
      'AVG PACE': 'PRŮM. TEMPO',
      'Active guided route {name}': 'Aktivní vodicí trasa {name}',
      'Activity': 'Aktivita',
      'Auto-Pause active — waiting for movement':
          'Auto-Pause aktivní — čekám na pohyb',
      'CADENCE': 'KADENCE',
      'ELEVATION': 'PŘEVÝŠENÍ',
      'Elliptical': 'Eliptický trenažér',
      'Football': 'Fotbal',
      'HEART RATE': 'SRDEČNÍ TEP',
      'Hide map': 'Skrýt mapu',
      'Hike': 'Turistika',
      'Hold to finish': 'Podržet pro cíl',
      'Interval guide': 'Intervalový průvodce',
      'Live Beacon requires an active backend and internet connection.':
          'Live Beacon vyžaduje aktivní připojení k backendu a internetu.',
      'Mountain Bike': 'Horské kolo',
      'Movement resumed — tracking continues':
          'Pohyb obnoven — měření pokračuje',
      'No gear selected': 'Bez vybraného vybavení',
      'PACE': 'TEMPO',
      '{dist} left in interval': 'Zbývá {dist} v intervalu',
      '{dist} remaining!': 'Zbývá {dist}!',
      'Resumed unfinished workout ({dist}). Tap Resume.':
          'Obnoven nedokončený trénink ({dist}). Klepněte na Pokračovat.',
      'Off route ({dist}). Return to line.':
          'Mimo trasu ({dist}). Vraťte se na čáru.',
      'Rep {index}/{total}': 'Úsek {index}/{total}',
      'Resume': 'Obnovit',
      'Ride': 'Cyklistika',
      'Rowing': 'Veslování',
      'Run': 'Běh',
      'Select active shoes or bike for recording':
          'Vybrat aktivní obuv nebo kolo pro záznam',
      'Select interval workout': 'Vybrat intervalový trénink',
      'Select saved route or import GPX':
          'Vybrat uloženou trasu nebo importovat GPX',
      'Set as default': 'Nastavit jako výchozí',
      'Show map': 'Zobrazit mapu',
      'Skating': 'Bruslení',
      'Skiing': 'Lyžování',
      'Snowboarding': 'Snowboard',
      'Strength Training': 'Silový trénink',
      'Swim': 'Plavání',
      'Switch map to dark mode': 'Přepnout mapu na tmavý režim',
      'Switch map to light mode': 'Přepnout mapu na světlý režim',
      'TERRITORY STOLEN FROM RIVAL!': 'ÚZEMÍ UKRADENO SOUPEŘI!',
      'TIME': 'ČAS',
      'Trail Run': 'Trailový běh',
      'Voice AI coach disabled': 'Hlasový AI kouč vypnut',
      'Voice AI coach enabled (splits & pace cues)':
          'Hlasový AI kouč zapnut (hlášení splitů & tempo)',
      'Walk': 'Chůze',
      'Warning, you are off the planned route!':
          'Pozor, jsi mimo naplánovanou trasu!',
      'Workout': 'Trénink',
      'Workout options': 'Možnosti tréninku',
      'Yoga': 'Jóga',
      '{count} splits': '{count} mezičasů',
      'Add all ({count})': 'Přidat vše ({count})',
      'Amount': 'Množství',
      'Camera is unavailable or missing permission.':
          'Fotoaparát není dostupný nebo nemá oprávnění.',
      'Camera unavailable: {error}': 'Fotoaparát není dostupný: {error}',
      'Carbs': 'Sacharidy',
      'Clear search': 'Vymazat vyhledávání',
      'Cookbook': 'Kuchařka',
      'Could not recognize the food — try e.g. "2 eggs, oats, banana".':
          'Nepodařilo se rozpoznat potravinu — zkus např. "2 vejce, ovesné vločky, banán".',
      'Custom': 'Vlastní',
      'Default dose': 'Výchozí dávka',
      'Default drink size': 'Výchozí objem nápoje',
      'Dose': 'Dávka',
      'Enter a valid numeric EAN/UPC code.':
          'Zadej platný číselný EAN/UPC kód.',
      'Enter barcode manually': 'Zadat čárový kód ručně',
      'This field is required.': 'Toto pole je povinné.',
      'Endurance & running system': 'Vytrvalostní a běžecký systém',
      'Personalized training, heart rate zone analysis, and recovery tracking.':
          'Personalizovaný trénink, analýza tepových zón a sledování regenerace organismu.',
      'Cloud backup restored!': 'Záloha byla úspěšně obnovena z cloudu!',
      'Apple User': 'Apple Uživatel',
      'Google User': 'Google Uživatel',
      'Already have a RUNCYRA account?': 'Již máte účet RUNCYRA?',
      'Sign in with Google or Apple to restore your data or create a new profile.':
          'Přihlaste se přes Google nebo Apple pro okamžité obnovení dat nebo pro registraci nového profilu.',
      'By continuing, you agree to the ': 'Pokračováním souhlasíte se ',
      ' and ': ' a ',
      'Error loading profile: {error}': 'Chyba při načítání profilu: {error}',
      'Active rest, sleep, and recovery':
          'Aktivní odpočinek, spánek a regenerace',
      'Standard training plan restored.':
          'Standardní tréninkový plán byl obnoven.',
      'Mode "{mode}" activated.': 'Režim "{mode}" byl aktivován.',
      'Plan target paces sped up by {delta} {unit}.':
          'Cílová tempa plánu byla zrychlena o {delta} {unit}.',
      'Plan target paces slowed down by {delta} {unit}.':
          'Cílová tempa plánu byla zpomalena o {delta} {unit}.',
      'No race': 'Bez závodu',
      'Add another': 'Přidat další',
      'Fat': 'Tuky',
      'Favorites': 'Oblíbené',
      'Hide technical details': 'Skrýt technické detaily',
      'Library': 'Knihovna',
      'Library is empty for this category.':
          'Knihovna je pro tuto kategorii prázdná.',
      'Library quick-add': 'Rychlé přidání z knihovny',
      'Lookup': 'Vyhledat',
      'Meal slot': 'Jídlo dne',
      'No favorites saved yet.': 'Zatím nemáš uložené žádné oblíbené položky.',
      'Open fitness cookbook': 'Otevřít fitness kuchařku',
      'Photo captured — dictate or type the ingredients (e.g. "chicken breast, rice, avocado").':
          'Fotka pořízena — nadiktuj nebo napiš suroviny (např. "kuřecí prsa, rýže, avokádo").',
      'Photograph a meal or label': 'Vyfotit jídlo nebo etiketu',
      'Point the camera at a barcode': 'Naměř fotoaparát na čárový kód',
      'Protein': 'Bílkoviny',
      'Quick AI meal log': 'Rychlý AI zápis jídla',
      'Recent': 'Nedávné',
      'Recipe': 'Recept',
      'Recipe template • quick-log ready': 'Šablona receptu • rychlý zápis',
      'Recognize': 'Rozpoznat',
      'Report issue': 'Nahlásit problém',
      'Report submitted successfully. Thank you!':
          'Hlášení bylo úspěšně odesláno. Děkujeme!',
      'Review recognized ingredients and add them in one tap':
          'Zkontroluj rozpoznané suroviny a přidej je jedním klepnutím',
      'Scan': 'Skenovat',
      'Search': 'Hledat',
      'Section temporarily unavailable': 'Sekce je dočasně nedostupná',
      'Sent': 'Odesláno',
      'Show technical details': 'Zobrazit technické detaily',
      'Text recognition failed — type or dictate the ingredients manually.':
          'Rozpoznání textu z fotky selhalo — napište nebo nadiktujte suroviny ručně.',
      'This section encountered an unexpected issue.':
          'Tato sekce narazila na neočekávaný problém.',
      'Timing': 'Načasování',
      'Turn off flashlight': 'Vypnout svítilnu',
      'Turn on flashlight': 'Zapnout svítilnu',
      'Voice meal entry': 'Hlasový zápis jídla',
      'Volume': 'Objem',
      'e.g. "3 eggs, 2 slices of bread and a banana"...':
          'Např. "3 vejce, 2 krajíce chleba a banán"...',
      'e.g. 8594001234567': 'Např. 8594001234567',
      'A clean coach-picked session for this week.':
          'Čistý trénink vybraný koučem pro tento týden.',
      'Analysis': 'Analýza',
      'Apply': 'Použít',
      'Athlete behavior': 'Chování sportovce',
      'Coach focus': 'Zaměření kouče',
      'Coach horizon exported into the training calendar.':
          'Výhled kouče byl exportován do tréninkového kalendáře.',
      'Coach week exported into the training calendar.':
          'Týden kouče byl exportován do tréninkového kalendáře.',
      'Decision engine': 'Rozhodovací jádro',
      'FRI': 'PÁ',
      'Generate coach week': 'Vygenerovat týden s koučem',
      'MON': 'PO',
      'Model: {model} · Readiness {score}/100':
          'Model: {model} · Připravenost {score}/100',
      'Outlook': 'Výhled',
      'Performance room': 'Výkonnostní místnost',
      'Plan a route on the map and save it for live navigation':
          'Naplánuj trasu na mapě a ulož ji pro živou navigaci',
      'Plan mode': 'Režim plánu',
      'Readiness cockpit': 'Kokpit připravenosti',
      'Route planning & maps': 'Plánování tras a mapy',
      'Run / week': 'Běh / týden',
      'SAT': 'SO',
      'SUN': 'NE',
      'Sharpen readiness': 'Vyladit připravenost',
      'Show active territory and captured segments':
          'Zobrazit aktivní území a zabrané segmenty',
      'Signal intelligence': 'Inteligence signálů',
      'Sync to calendar': 'Sync do kalendáře',
      'Synced': 'Synchronizováno',
      'THU': 'ČT',
      'TUE': 'ÚT',
      'Update readiness': 'Aktualizovat připravenost',
      'WED': 'ST',
      'Week control': 'Kontrola týdne',
      'Weekly overview': 'Týdenní přehled',
      '{count} days': '{count} dní',
      'NOTIFICATIONS & REMINDERS': 'NOTIFIKACE A PŘIPOMÍNKY',
      'Manage permission status, reminder categories, daily training time, and quiet hours.':
          'Spravuj oprávnění systému, kategorie připomínek, denní čas tréninku a tiché hodiny.',
      'System Permissions': 'Systémová oprávnění',
      'Allowed by the OS for alerts and reminders':
          'Povoleno systémem pro upozornění a připomínky',
      'Tap to enable notifications in system settings':
          'Klepnutím povolíš notifikace v nastavení systému',
      'Allowed': 'Povoleno',
      'Not allowed': 'Nepovoleno',
      'Notifications enabled': 'Notifikace povoleny',
      'Notifications remain disabled in system settings.':
          'Notifikace zůstávají v nastavení systému vypnuté.',
      'Training Reminders': 'Tréninkové připomínky',
      'Daily prompt for your planned workout':
          'Denní upozornění na naplánovaný trénink',
      'AI Plan Adaptations': 'Úpravy AI plánu',
      'Alerts when your coach adjusts the schedule':
          'Upozornění, když trenér upraví rozpis',
      'Weekly Summary': 'Týdenní shrnutí',
      'Sunday evening performance recap': 'Nedělní večerní přehled výkonu',
      'Cycle Reminders': 'Připomínky cyklu',
      'Phase-aware load and recovery guidance':
          'Doporučení zátěže a regenerace podle fáze',
      'Reminder when new daily challenges reset':
          'Upozornění na obnovení denních výzev',
      'Reminder Time': 'Čas připomínky',
      'Default time for daily workout reminders':
          'Výchozí čas denních tréninkových připomínek',
      'Quiet Hours': 'Tiché hodiny',
      'Defer reminders scheduled during rest hours':
          'Odloží připomínky naplánované na dobu odpočinku',
      'Quiet Hours Window': 'Rozsah tichých hodin',
      'Quiet Hours Start': 'Začátek tichých hodin',
      'Quiet Hours End': 'Konec tichých hodin',
      'Tap to change start and end hours':
          'Klepnutím změníš počáteční a koncovou hodinu',
      'Move': 'Přesunout',
      'Workout moved': 'Trénink přesunut',
      'Workouts swapped': 'Tréninky prohozeny',
      'Upgrade plan': 'Upgradovat tarif',
      'Store unavailable. Please try again later.':
          'Obchod není momentálně dostupný. Zkuste to prosím později.',
      'Could not load store prices.': 'Nepodařilo se načíst ceny z obchodu.',
      'Workout skipped': 'Trénink přeskočen',
      'Planned': 'Naplánováno',
      'Distance (km)': 'Vzdálenost (km)',
      'Distance (mi)': 'Vzdálenost (mi)',
      'Average Pace (min/km)': 'Průměrné tempo (min/km)',
      'Average Pace (min/mi)': 'Průměrné tempo (min/mi)',
      'Elevation Gain (m)': 'Převýšení (m)',
      'Elevation Gain (ft)': 'Převýšení (ft)',
      'Loading': 'Načítání',
      'Skip to main content': 'Přeskočit na hlavní obsah',
      'Skip to training content': 'Přeskočit na obsah tréninku',
      'Primary navigation': 'Hlavní navigace',
      'Section navigation': 'Navigace sekcí',
      'Main content': 'Hlavní obsah',
      'Context menu': 'Kontextová nabídka',
      'Assign race talent slot': 'Přiřadit slot závodního talentu',
      'Halo blur': 'Rozostření záře',
      'Glass opacity': 'Průhlednost skla',
      'Metric font size': 'Velikost písma metriky',
      'Training sections': 'Sekce tréninku',
      'Open Terms of Service': 'Otevřít podmínky služby',
      'Overview': 'Přehled',
      'Distance': 'Vzdálenost',
      'Duration': 'Doba trvání',
      'Power': 'Výkon',
      'Heart Rate': 'Tepová frekvence',
      'Calories': 'Kalorie',
      'Delete Activity': 'Smazat aktivitu',
      'All': 'Vše',
      'Write a comment...': 'Napsat komentář...',
      'Upgrade': 'Upgradovat',
      'Training Label': 'Štítek tréninku',
      'Search ingredient database...': 'Hledat v databázi surovin...',
      'Search chicken, oats, sweet, pasta...':
          'Hledat kuře, vločky, sladké, těstoviny...',
      'Schedule': 'Rozvrh',
      'Saved': 'Uloženo',
      'Save 1 serving': 'Uložit 1 porci',
      'Required': 'Povinné',
      'Primary metric': 'Hlavní metrika',
      'Post-Workout Story': 'Příběh po tréninku',
      'Notes': 'Poznámky',
      'Ingredients': 'Suroviny',
      'HRV': 'HRV',
      'Failed to send message': 'Zprávu se nepodařilo odeslat',
      'Equipment': 'Vybavení',
      'Edit Workout': 'Upravit trénink',
      'Critical Power (CP)': 'Kritický výkon (CP)',
      'Contact support': 'Kontaktovat podporu',
      'Rotate left': 'Otočit doleva',
      'Rotate right': 'Otočit doprava',
      'Tilt up': 'Naklonit nahoru',
      'Tilt down': 'Naklonit dolů',
      'Pause animation': 'Pozastavit animaci',
      'Resume animation': 'Obnovit animaci',
      'Reset view': 'Obnovit zobrazení',
      'Strava is not connected. Connect your account in settings.':
          'Strava není připojena. Propoj svůj účet v nastavení.',
      'Strava synced: {count} new workouts.':
          'Strava synchronizována: {count} nových tréninků.',
      'time': 'čas',
      'All sports': 'Všechny sporty',
      'Walking': 'Chůze',
      'Swimming': 'Plavání',
      'Hiking trails': 'Turistické trasy',
      'Claimed territories': 'Obsazená území',
      'Rival territories': 'Území soupeřů',
      'Dark map mode': 'Tmavý režim mapy',
      'Search place or area': 'Hledat místo nebo oblast',
      'Search place or area...': 'Hledat místo nebo oblast...',
      'Territory': 'Území',
      'Territory conquest': 'Obsazování území',
      '{label} • {area} • #{rank}': '{label} • {area} • #{rank}',
      '{label} • #{rank}': '{label} • #{rank}',
      'Light map': 'Světlá mapa',
      'Dark map': 'Tmavá mapa',
      'Loading routes...': 'Načítám trasy...',
      '{count} routes • {dist}': '{count} tras • {dist}',
      'Show all': 'Zobrazit vše',
      'Route Planner': 'Plánovač tras',
      'Rest day or no workout': 'Volný den nebo bez tréninku',
      'Coach can schedule {count} sessions here':
          'Coach sem může naplánovat {count} session',
      'Coach uses priority to pick the main taper and race-week focus.':
          'Coach podle priority vybírá hlavní taper a race-week focus.',
      'Muscles & Strength': 'Svaly & Posilování',
      'Close search': 'Zavřít hledání',
      'Search log': 'Hledat v deníku',
      'Search run or note': 'Hledat běh nebo poznámku',
      'Search run or note...': 'Hledat běh nebo poznámku...',
      'Average': 'Průměr',
      'Set monthly volume goal': 'Nastavit měsíční objemový cíl',
      'Set weekly volume goal': 'Nastavit týdenní objemový cíl',
      'Goal reached!': 'Cíl splněn!',
      'Ahead +{dist}': 'Napřed +{dist}',
      'Behind {dist}': 'Ztráta {dist}',
      'On goal pace': 'V tempu cíle',
      '{dist} remaining': 'Zbývá {dist}',
      '{goal} {dist}, tap to edit': '{goal} {dist}, klepnutím upravíte',
      'Monthly goal': 'Měsíční cíl',
      '{pct}% complete': '{pct} % splněno',
      'Adjust monthly goal in mi': 'Upravit měsíční cíl v mi',
      'Adjust monthly goal in km': 'Upravit měsíční cíl v km',
      'Adjust weekly goal in mi': 'Upravit týdenní cíl v mi',
      'Adjust weekly goal in km': 'Upravit týdenní cíl v km',
      'No activities yet': 'Zatím žádné aktivity',
      'Tap the + button above to log your first run or sync your Strava account.':
          'Klepnutím na tlačítko + nahoře zaznamenejte první běh nebo synchronizujte účet Strava.',
      'No activities match the filter': 'Žádné aktivity neodpovídají filtru',
      'DISTANCE & TIME': 'VZDÁLENOST & ČAS',
      '+{m} m elevation gain': '+{m} m nastoupáno',
      'Flat terrain': 'Rovnoměrný terén',
      'HEART RATE & LOAD': 'TEP & ZÁTĚŽ',
      'PERCEIVED EFFORT': 'VNÍMANÉ ÚSILÍ',
      'Effort {rpe}/10': 'Úsilí {rpe}/10',
      'No HR sensor': 'Bez HR snímače',
      'GEAR & TYPE': 'VÝBAVA & TYP',
      'Race': 'Závod',
      'All-out race': 'Ostrý závod',
      'Regular workout': 'Běžný trénink',
      '🏁 {label}': '🏁 {label}',
      'Aerobic': 'Aerobní',
      'Tempo': 'Tempo',
      'Base': 'Základ',
      'Monthly volume goal': 'Měsíční objemový cíl',
      'Weekly volume goal': 'Týdenní objemový cíl',
      'Track ongoing mileage progress against the month pace.':
          'Sledujte průběžné plnění kilometráže vůči tempu měsíce.',
      'Goal appears in the weekly overview and WidgetKit card.':
          'Cíl se zobrazí v přehledu týdne i na WidgetKit kartě.',
      'Target distance ({unit})': 'Cílová vzdálenost ({unit})',
      'Delete goal?': 'Smazat cíl?',
      'Are you sure you want to remove the saved volume goal?':
          'Opravdu chceš odstranit uložený objemový cíl?',
      'Delete goal': 'Smazat cíl',
      'Save goal': 'Uložit cíl',
      'REST': 'ODPOČINEK',
      'Balanced': 'Vyvážený stav',
      'Got it': 'Rozumím',
      'Record options': 'Možnosti záznamu',
      'Sort equipment': 'Seřadit vybavení',
      'Equipment item actions': 'Akce položky vybavení',
      'Connection options': 'Možnosti propojení',
      'Use arrow keys to pan, plus or minus to zoom':
          'Použijte šipky pro posun, plus nebo minus pro přiblížení',
      'Interactive map': 'Interaktivní mapa',
      'Route planner map': 'Mapa plánovače tras',
      'Route preview map': 'Náhledová mapa trasy',
      'Live spectator tracking map': 'Mapa živého sledování pro diváky',
      'Masked route preview map': 'Náhledová mapa skryté trasy',
      'Workout route map': 'Mapa trasy tréninku',
      'Privacy zone map': 'Mapa zóny soukromí',
      'Ghost duel comparison map': 'Mapa porovnání s duchem',
      'Map layers': 'Vrstvy mapy',
      'Align north': 'Srovnat na sever',
      'Discard recovery checkpoint?': 'Zahodit záložní bod tréninku?',
      'This permanently deletes the interrupted workout checkpoint and cannot be undone.':
          'Tímto trvale smažeš přerušený záznam tréninku a akci nelze vrátit zpět.',
      'Confirm training purchase?': 'Potvrdit nákup tréninku?',
      'Start "{name}" for {cost} coins?': 'Spustit "{name}" za {cost} mincí?',
      'Sign sponsor contract?': 'Podepsat sponzorskou smlouvu?',
      'Upgrade structure?': 'Vylepšit budovu?',
      'Upgrade {name} to Level {level} for {cost} stamina points?':
          'Vylepšit {name} na úroveň {level} za {cost} bodů výdrže?',
      'Delete set?': 'Smazat sérii?',
      'Remove set #{number} from {exercise}?':
          'Odstranit sérii č. {number} z cviku {exercise}?',
      'Refund talent rank?': 'Vrátit úroveň talentu?',
      'Refund {points} from "{name}" for {coins}?':
          'Vrátit {points} z "{name}" za {coins}?',
      'Refund': 'Vrátit',
      'Load talent preset?': 'Načíst předvolbu talentů?',
      'Load "{name}" for {cost} coins? Current build ranks will be replaced.':
          'Načíst "{name}" za {cost} mincí? Současné body talentů budou nahrazeny.',
      'Load "{name}" and replace your current build ranks?':
          'Načíst "{name}" a nahradit současné rozložení talentů?',
      'Remove route stop?': 'Odstranit zastávku z trasy?',
      'Remove "{name}" from this itinerary?':
          'Odstranit "{name}" z tohoto itineráře?',
      'Delete stop': 'Smazat zastávku',
    },
    'de': <String, String>{
      'Quick add': 'Schnell hinzufügen',
      'Verification failed. Please try again.':
          'Überprüfung fehlgeschlagen. Bitte versuche es erneut.',
      'Browse popular meals, filter them, save 1 serving to Library and log them fast.':
          'Beliebte Mahlzeiten durchsuchen, filtern, 1 Portion in der Bibliothek speichern und schnell erfassen.',
      'Build a complete item from ingredients and exact amounts':
          'Erstelle einen kompletten Eintrag aus Zutaten und genauen Mengen',
      'No recent {category}s yet.':
          'Noch keine aktuellen Einträge ({category}).',
      'Searching food': 'Suche Lebensmittel',
      'Normal': 'Normal',
      'Illness': 'Krankheit',
      'Injury': 'Verletzung',
      'Vacation': 'Urlaub',
      'Taper': 'Taper',
      'Standard progression toward your goal race.':
          'Standard-Progression bis zu deinem Zielrennen.',
      'Disables intensity, prioritizes rest and safe return.':
          'Deaktiviert Intensität und priorisiert Ruhe sowie eine sichere Rückkehr.',
      'Replaces impact runs with gentle recovery and mobility.':
          'Ersetzt belastende Läufe durch sanfte Erholung und Mobilität.',
      'Reduces volume by 30% to maintain fitness while traveling.':
          'Reduziert den Umfang um 30 %, um die Form auf Reisen zu halten.',
      'Reduces volume by 25% while keeping short strides.':
          'Reduziert den Umfang um 25 % bei kurzen Steigerungen.',
      'Cycling cadence': 'Trittfrequenz',
      'Cycling': 'Radfahren',
      'Marathon': 'Marathon',
      'Duathlon': 'Duathlon',
      'Units': 'Einheiten',
      'Metric (km)': 'Metrisch (km)',
      'Imperial (mi)': 'Imperial (mi)',
      'Choose metric (km, min/km) or imperial (mi, min/mi) units.':
          'Wähle metrische (km, min/km) oder imperiale (mi, min/mi) Einheiten.',
      'Product name': 'Produktname',
      'Calories (kcal)': 'Kalorien (kcal)',
      'Protein (g)': 'Protein (g)',
      'Carbs (g)': 'Kohlenhydrate (g)',
      'Fat (g)': 'Fett (g)',
      'Enter calories or macros before saving.':
          'Bitte gib vor dem Speichern Kalorien oder Makros ein.',
      'Enter valid non-negative numbers.':
          'Bitte gib gültige nicht-negative Zahlen ein.',
      'Save item': 'Eintrag speichern',
      'This barcode is not in the nutrition database yet. Enter its name and macros before saving.':
          'Dieser Barcode ist noch nicht in der Datenbank. Gib vor dem Speichern Namen und Makros ein.',
      'STARTER BUNDLE': 'STARTER-PAKET',
      'One-time bundle': 'Einmaliges Paket',
      'Loading store prices...': 'Store-Preise werden geladen...',
      'Failed to load chats': 'Chats konnten nicht geladen werden',
      'Failed to load messages': 'Nachrichten konnten nicht geladen werden',
      'Adjust based on current fatigue': 'Anpassung an die aktuelle Ermüdung',
      'How should I adjust today’s run based on fatigue?':
          'Wie sollte ich den heutigen Lauf an meine Ermüdung anpassen?',
      'Sleep & HRV': 'Schlaf & HRV',
      'Morning readiness for training': 'Morgendliche Trainingsbereitschaft',
      'What do my HRV and sleep quality say?':
          'Was sagen meine HRV und Schlafqualität aus?',
      'Race Pace': 'Renntempo',
      'Pacing and effort distribution': 'Pacing und Krafteinteilung',
      'Suggest an optimal pace for my next race':
          'Schlage ein optimales Tempo für mein nächstes Rennen vor',
      'AI TRAINING COACH': 'KI-TRAININGSTRAINER',
      'Training Consultant': 'Trainingsberater',
      'Physiology, training zones, and recovery in one place.':
          'Physiologie, Trainingszonen und Erholung an einem Ort.',
      'Give me a tough challenge for today!':
          'Gib mir eine harte Herausforderung für heute!',
      'What are my weak spots and what should I focus on?':
          'Was sind meine Schwachstellen und worauf sollte ich mich konzentrieren?',
      'What is my ACWR ratio and what does it mean?':
          'Wie lautet mein ACWR-Verhältnis und was bedeutet es?',
      'Copied': 'Kopiert',
      'Copy': 'Kopieren',
      'Beginner (0–15 km/week)': 'Anfänger (0–15 km/Woche)',
      'Regular runner (15–45 km/week)': 'Regelmäßiger Läufer (15–45 km/Woche)',
      'Competitive racer (45+ km/week)': 'Wettkampfläufer (45+ km/Woche)',
      'Could not connect to Apple Health or GPS. You can enable it anytime in Settings.':
          'Verbindung zu Apple Health oder GPS fehlgeschlagen. Du kannst sie jederzeit in den Einstellungen aktivieren.',
      'Skip': 'Überspringen',
      'Preparing plan...': 'Plan wird erstellt...',
      'Enter app': 'App öffnen',
      'Continue': 'Weiter',
      'Running telemetry': 'Laufelemetrie',
      'of the next generation': 'der nächsten Generation',
      'Combining Garmin predictions, Whoop biometrics, and calm precision on every kilometer.':
          'Kombiniert Garmin-Prognosen, Whoop-Biometrie und ruhige Präzision auf jedem Kilometer.',
      'Real-time physiologically adjusted pace based on the Minetti gradient model.':
          'Physiologisch angepasstes Tempo in Echtzeit nach dem Minetti-Steigungsmodell.',
      'Whoop Day Strain & Recovery': 'Whoop Day Strain & Erholung',
      'Autonomous strain target (0–21) computed from heart rate variability (HRV).':
          'Autonomes Belastungsziel (0–21), berechnet aus der Herzfrequenzvariabilität (HRV).',
      '5K, 10K, half marathon, and marathon race time predictions calibrated to your training.':
          '5K-, 10K-, Halbmarathon- und Marathon-Prognosen kalibriert auf dein Training.',
      'PRIVACY & DATA': 'DATENSCHUTZ & DATEN',
      'Your data belongs only to you': 'Deine Daten gehören nur dir',
      'All routes, heart rate, and sleep telemetry stay exclusively in encrypted storage on your device.':
          'Alle Routen, Herzfrequenz- und Schlafdaten bleiben ausschließlich verschlüsselt auf deinem Gerät.',
      'Encrypted local AES-256 storage':
          'Verschlüsselter lokaler AES-256-Speicher',
      'Routes and data are never sent to ad brokers.':
          'Routen und Daten werden niemals an Werbenetzwerke gesendet.',
      'Automatic Apple Health import': 'Automatischer Apple-Health-Import',
      'Resting heart rate, sleep debt, and morning HRV for recovery calculations.':
          'Ruhepuls, Schlafdefizit und morgendliche HRV für die Erholungsberechnung.',
      'Background GPS recording': 'GPS-Aufzeichnung im Hintergrund',
      'Accurate pace and kilometer split tracking even while the screen is locked.':
          'Präzises Tempo- und Kilometer-Split-Tracking auch bei gesperrtem Bildschirm.',
      'Apple Health connected': 'Apple Health verbunden',
      'Connecting...': 'Verbinde...',
      'Enable Apple Health & GPS': 'Apple Health & GPS aktivieren',
      'PHYSIOLOGICAL CALIBRATION': 'PHYSIOLOGISCHE KALIBRIERUNG',
      'Profile calibration': 'Profilkalibrierung',
      'Algorithms tailor race time estimates and strain zones to your current fitness.':
          'Algorithmen passen Rennprognosen und Belastungszonen an deine Fitness an.',
      'RUNNING EXPERIENCE': 'LAUFERFAHRUNG',
      'MAIN GOAL / RACE': 'HAUPTZIEL / RENNEN',
      'Fitness & speed': 'Fitness & Tempo',
      'WEEKLY TARGET VOLUME': 'WÖCHENTLICHES ZIELVOLUMEN',
      ' km / week': ' km / Woche',
      'STATUS: READY': 'STATUS: BEREIT',
      'Everything is ready': 'Alles ist bereit',
      'Lace up, grab your headphones, and run. Your 8-week starter plan, map, and predictions are ready for the first kilometer.':
          'Schuhe schnüren, Kopfhörer auf und los. Dein 8-Wochen-Startplan, die Karte und Prognosen sind bereit.',
      'WEEKLY GOAL': 'WOCHENZIEL',
      '{km} km / week': '{km} km / Woche',
      'STARTER PLAN': 'STARTPLAN',
      '8 weeks • {goal}': '8 Wochen • {goal}',
      'Apple Health & WidgetKit active': 'Apple Health & WidgetKit aktiv',
      'WidgetKit & Live Activities active': 'WidgetKit & Live Activities aktiv',
      'Add the RunCyra widget to your Lock Screen and Home Screen.':
          'Füge das RunCyra-Widget deinem Sperr- und Home-Bildschirm hinzu.',
      'Unlock full AI pace analysis, satellite maps, and ad-free 9:16 stickers.':
          'Schalte volle KI-Tempoanalyse, Satellitenkarten und werbefreie 9:16-Sticker frei.',
      'View Runcyra Pro plans': 'Runcyra-Pro-Tarife ansehen',
      'No target race': 'Kein Zielrennen',
      'Athletics': 'Athletik',
      'Training': 'Training',
      'Nutrition': 'Ernahrung',
      'Profile': 'Profil',
      'Settings': 'Einstellungen',
      'Language': 'Sprache',
      'ABOUT': 'INFO',
      'Not set': 'Nicht eingerichtet',
      'Connected': 'Verbunden',
      'Disconnected': 'Getrennt',
      'Sign out': 'Abmelden',
      'Refreshing...': 'Aktualisiere...',
      'Refresh': 'Aktualisieren',
      'Refreshed': 'Aktualisiert',
      'Technical view': 'Technische Ansicht',
      'Exercise category filter': 'Übungskategorie-Filter',
      'Refresh diagnostics': 'Diagnose aktualisieren',
      'Connect': 'Verbinden',
      'Disconnected from Strava': 'Strava wurde getrennt',
      'Failed to connect to Strava': 'Verbindung mit Strava fehlgeschlagen',
      'Běh': 'Lauf',
      'Kolo': 'Rad',
      'Sdílet': 'Teilen',
      'Uložit PNG': 'PNG speichern',
      'Vše': 'Alles',
      'Privacy Policy': 'Datenschutz',
      'Terms of Service': 'Nutzungsbedingungen',
      'OK': 'OK',
      'Disconnect Strava?': 'Strava trennen?',
      'This will stop syncing activities from Strava. Your existing synced activities will remain in the app.':
          'Dadurch wird die Synchronisierung mit Strava beendet. Bereits synchronisierte Aktivitaten bleiben in der App.',
      'Cancel': 'Abbrechen',
      'Disconnect': 'Trennen',
      'Could not launch URL': 'URL konnte nicht geoffnet werden',
      'Strava': 'Strava',
      'Open Terms of Service': 'Nutzungsbedingungen offnen',
      'Failed to load profile': 'Profil konnte nicht geladen werden',
      'AI Coach Chat': 'AI Coach Chat',
      'Coach Persona': 'Coach-Persona',
      'Listening...': 'Zuhören...',
      'Playing Coach Voice...': 'Coach-Stimme abspielen...',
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
      'Perfect Exchange!': 'Perfekte Übergabe!',
      'Good Exchange': 'Gute Übergabe',
      'Poor Exchange': 'Schlechte Übergabe',
      'Baton Dropped!': 'Stab fallen gelassen!',
      'Disqualified!': 'Disqualifiziert!',
      'Dismiss': 'Schließen',
      'Rival Teams': 'Gegnerische Teams',
      'Exchanges': 'Übergaben',
      'Baton pass minigame': 'Stabübergabe-Minispiel',
      'Combined Events': 'Mehrkämpfe',
      'Decathlon': 'Zehnkampf',
      'Heptathlon': 'Siebenkampf',
      'Start Combined Event': 'Mehrkampf starten',
      'Rivals': 'Gegner',
      'Current Event': 'Aktuelle Disziplin',
      'Standings': 'Platzierungen',
      'Diamond League': 'Diamond League',
      'Foul!': 'Fehlversuch!',
      'Perfect Attempt!': 'Perfekter Versuch!',
      'Good Attempt': 'Guter Versuch',
      'Poor Attempt': 'Schlechter Versuch',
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
      'Card Theme': 'Kartendesign',
      'Classic': 'Klassisch',
      'Cyberpunk': 'Cyberpunk',
      'Dark Neon': 'Dunkles Neon',
      'Minimalist': 'Minimalistisch',
      'Shoe rotation stats': 'Schuhrotation-Statistiken',
      // Icon-only controls carry their label as a tooltip, and that tooltip
      // is what a screen reader announces. Without these entries every one
      // of them stays English.
      'Back': 'Zurück',
      'Forward': 'Vorwärts',
      'Send': 'Senden',
      'Notifications': 'Benachrichtigungen',
      'Play voice message': 'Sprachnachricht abspielen',
      'Stop voice playback': 'Sprachwiedergabe stoppen',
      'Enter fullscreen': 'Vollbild',
      'Collapse': 'Einklappen',
      'Expand': 'Ausklappen',
      'Bookmark': 'Merken',
      'Favourite': 'Favorit',
      'Scan code': 'Code scannen',
      'Connection': 'Verbindung',
      'Sensors': 'Sensoren',
      'Previous month': 'Vorheriger Monat',
      'Next month': 'Nächster Monat',
      'Confirm': 'Bestätigen',
      'Previous': 'Zurück',
      'Next': 'Weiter',
      'Next week': 'Nächste Woche',
      'Previous day': 'Vorheriger Tag',
      'Next day': 'Nächster Tag',
      'Fantasy pick': 'Fantasy-Tipp',
      'Presets': 'Voreinstellungen',
      'Reset': 'Zurücksetzen',
      'Open': 'Öffnen',
      'Decrease': 'Verringern',
      'Increase': 'Erhöhen',
      'Decrease {label}': '{label} verringern',
      'Increase {label}': '{label} erhöhen',
      'Delete {name}': '{name} löschen',
      'Remove {name}': '{name} entfernen',
      'Water': 'Wasser',
      'Weight': 'Gewicht',
      'Reps': 'Wiederholungen',
      'Pace': 'Tempo',
      // Bulk UI localisation pass.
      '36h Carb Load Strategy': '36h-Carboloading-Strategie',
      '9:16 AI REEL / STORY STUDIO': '9:16 AI REEL-/STORY-STUDIO',
      'A coach week should be staged, not merely survived.':
          'Eine Trainerwoche will inszeniert werden, nicht bloß überstanden.',
      'A day arranged around leverage, not around empty hours.':
          'Ein Tag, der um Hebelwirkung herum gebaut ist, nicht um leere Stunden.',
      'A premium progression system for PBs, calibrated by event type and current performance banding.':
          'Ein Premium-Progressionssystem für PBs, kalibriert nach Disziplintyp und aktuellem Leistungsband.',
      'A strong activity detail should not stop at interpretation. It should make the next smart action obvious.':
          'Ein starkes Aktivitätsdetail sollte nicht bei der Interpretation aufhören. Es sollte den nächsten klugen Schritt offensichtlich machen.',
      'A strong plan is not just physiologically smart. It also survives real weeks, protects key sessions, and recovers quickly when things slip.':
          'Ein starker Plan ist nicht nur physiologisch klug. Er übersteht auch echte Wochen, schützt Schlüsseleinheiten und erholt sich schnell, wenn etwas schiefgeht.',
      'ATHLETICS PB STORY': 'LEICHTATHLETIK-PB-STORY',
      'Accept Result': 'Ergebnis annehmen',
      'Acceptable Use': 'Zulässige Nutzung',
      'Acceptance of Terms': 'Zustimmung zu den Bedingungen',
      'Action Steps': 'Handlungsschritte',
      'Active Source Layer': 'Aktive Quellenebene',
      'Activity Feed': 'Aktivitäten-Feed',
      'just now': 'gerade eben',
      'Activity saved to training log':
          'Aktivität im Trainingstagebuch gespeichert',
      'Adaptation opportunities': 'Chancen zur Anpassung',
      'Adaptation scorecard': 'Anpassungsbilanz',
      'Add Record': 'Eintrag hinzufügen',
      'Add another discipline': 'Weitere Disziplin hinzufügen',
      'Add your own item to the database and library':
          'Füge dein eigenes Element zur Datenbank und Bibliothek hinzu',
      'Advanced Metrics': 'Erweiterte Metriken',
      'Anytime': 'Jederzeit',
      'Apple Watch can flow in cleanly through Apple Health. Garmin and COROS can feed the same dashboard too when they sync into Apple Health or Health Connect.':
          'Die Apple Watch lässt sich sauber über Apple Health anbinden. Garmin und COROS können dasselbe Dashboard ebenfalls speisen, wenn sie sich mit Apple Health oder Health Connect synchronisieren.',
      'Athlete Academy': 'Athleten-Akademie',
      'Athlete blueprint': 'Athleten-Blaupause',
      'Athletics Leaderboard': 'Leichtathletik-Rangliste',
      'Athletics Watchlist': 'Leichtathletik-Watchlist',
      'Automatically recalculated from your saved activities and current filters.':
          'Automatisch aus deinen gespeicherten Aktivitäten und den aktuellen Filtern neu berechnet.',
      'Autopilot cues': 'Autopilot-Hinweise',
      'Avg readiness': 'Durchschn. Bereitschaft',
      'BACK': 'ZURÜCK',
      'BENEFITS & PHYSIOLOGY': 'NUTZEN & PHYSIOLOGIE',
      'BIOENERGETICS MAP': 'BIOENERGETIK-KARTE',
      'Barcode not found': 'Barcode nicht gefunden',
      'Behavior goals': 'Verhaltensziele',
      'Benchmark gaps': 'Benchmark-Lücken',
      'Block momentum': 'Block-Momentum',
      'Block narrative': 'Erzählung des Blocks',
      'Block roadmap': 'Blockfahrplan',
      'Build your equipment locker': 'Bau dir dein Ausrüstungsfach auf',
      'Built in RUNCYRA': 'Erstellt in RUNCYRA',
      'By accessing or using RUNCYRA ("the App"), you agree to be bound by these Terms of Service. If you do not agree to these terms, please do not use the App.':
          'Mit dem Zugriff auf RUNCYRA („die App“) oder deren Nutzung erklärst du dich mit diesen Nutzungsbedingungen einverstanden. Wenn du diesen Bedingungen nicht zustimmst, nutze die App bitte nicht.',
      'SHOW 3D': '3D ANZEIGEN',
      'HIDE 3D': '3D AUSBLENDEN',
      'AVERAGE PACE': 'DURCHSCHNITTLICHE PACE',
      'WATCH THE WALL': 'VORSICHT VOR DER WAND',
      'STABLE FUEL': 'STABILER TREIBSTOFF',
      'Calories burned': 'Verbrannte Kalorien',
      'Carbohydrates': 'Kohlenhydrate',
      'Hourly expenditure': 'Stündlicher Verbrauch',
      'Fluid loss': 'Flüssigkeitsverlust',
      'Swipe finger across the graph to inspect route kilometers':
          'Wischen Sie über das Diagramm, um die Streckenkilometer zu untersuchen',
      'CHALLENGES': 'HERAUSFORDERUNGEN',
      'CLAIM REWARD': 'BELOHNUNG ABHOLEN',
      'COACH NOTES': 'TRAINERNOTIZEN',
      'Camera': 'Kamera',
      'Change route': 'Route ändern',
      'Changes to Terms': 'Änderungen der Bedingungen',
      'Changes to This Policy': 'Änderungen dieser Richtlinie',
      'Checklist': 'Checkliste',
      'Choose Photo Source': 'Fotoquelle wählen',
      'Clear filters': 'Filter zurücksetzen',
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
      'Coach signal': 'Coach-Signal',
      'Coach snapshot': 'Coach-Überblick',
      'Coach transparency': 'Coach-Transparenz',
      'Coach trust summary': 'Zusammenfassung des Coach-Vertrauens',
      'Coach week': 'Coach-Woche',
      'Coach week outlook': 'Coach-Wochenausblick',
      'Complete rest. Keep the day psychologically easy too.':
          'Vollständige Ruhe. Halte den Tag auch mental leicht.',
      'Compliance forecast': 'Prognose der Planeinhaltung',
      'Confidence': 'Konfidenz',
      'Confidence pulse': 'Vertrauens-Puls',
      'Connect heart rate, pace, or power streams to unlock this view.':
          'Verbinde Herzfrequenz-, Tempo- oder Leistungsdaten, um diese Ansicht freizuschalten.',
      'Connected data': 'Verbundene Daten',
      'Consistency economics': 'Ökonomie der Konstanz',
      'Consistency rescue': 'Konstanz-Rettung',
      'Contact Us': 'Kontaktiere uns',
      'Control tower': 'Kontrollturm',
      'Cost of aggression': 'Preis der Aggressivität',
      'Create a new ladder and start tracking what unlocks each next tier.':
          'Erstelle eine neue Leiter und verfolge, was die jeweils nächste Stufe freischaltet.',
      'Current tier progress': 'Fortschritt in der aktuellen Stufe',
      'Cycle Command Center': 'Zyklus-Kommandozentrale',
      'Cycle structure': 'Zyklusstruktur',
      'DECISION SUPPORT ENGINE': 'ENGINE FÜR ENTSCHEIDUNGSUNTERSTÜTZUNG',
      'DEMO': 'DEMO',
      'Daily Recovery Cockpit': 'Regenerations-Übersicht',
      'Daily and weekly challenges should feel like a live mission board, not a passive checklist. This is where return pressure stays visible between meets.':
          'Tages- und Wochen-Challenges sollen sich wie ein lebendiges Missionsboard anfühlen, nicht wie eine passive Checkliste. Hier bleibt der Rückkehrdruck zwischen den Wettkämpfen sichtbar.',
      'Daily coach call': 'Tägliche Coach-Entscheidung',
      'Data Storage and Security': 'Datenspeicherung und Sicherheit',
      'Data and Accuracy': 'Daten und Genauigkeit',
      'Data quality audit': 'Datenqualitäts-Audit',
      'Date': 'Datum',
      'Day Planner': 'Tagesplaner',
      'Day mission': 'Tagesmission',
      'Decision debt': 'Entscheidungsschuld',
      'Decision windows': 'Entscheidungsfenster',
      'Default': 'Standard',
      'Delete Record': 'Eintrag löschen',
      'Description': 'Beschreibung',
      'Description of Service': 'Beschreibung des Dienstes',
      'Discard': 'Verwerfen',
      'Disciplines': 'Disziplinen',
      'Distribution': 'Verteilung',
      'Durability watch': 'Haltbarkeitsüberwachung',
      'ELITE TIMING ARCHITECTURE': 'ELITE-TIMING-ARCHITEKTUR',
      'ENTER RACE': 'RENNEN BETRETEN',
      'EVENT SCHEDULE': 'WETTKAMPFPLAN',
      'EXPORT TO REELS / STORIES': 'IN REELS / STORIES EXPORTIEREN',
      'Each card should answer one question fast: is this venue worth another check, and why now?':
          'Jede Karte sollte eine Frage schnell beantworten: Ist dieser Ort einen weiteren Blick wert, und warum gerade jetzt?',
      'Each phase has a job, and most wasted weeks come from drifting away from that job without noticing.':
          'Jede Phase hat eine Aufgabe, und die meisten verschwendeten Wochen entstehen, weil man unbemerkt davon abdriftet.',
      'Edit Name': 'Namen bearbeiten',
      'Educational content only. For medical conditions, eating disorders, or persistent symptoms (fatigue, injuries, GI issues), involve a qualified clinician or sports dietitian.':
          'Nur zu Bildungszwecken. Bei Erkrankungen, Essstörungen oder anhaltenden Symptomen (Müdigkeit, Verletzungen, Magen-Darm-Beschwerden) wende dich an eine qualifizierte Ärztin, einen qualifizierten Arzt oder eine Sporternährungsfachkraft.',
      'Elevation': 'Höhenmeter',
      'Elevation Profile': 'Höhenprofil',
      'Evening': 'Abend',
      'Event proximity pressure': 'Druck durch den nahenden Wettkampf',
      'Execution checkpoints': 'Umsetzungs-Checkpoints',
      'Execution robustness': 'Robustheit der Umsetzung',
      'Execution simplicity': 'Einfachheit der Umsetzung',
      'Export the current coach horizon to calendar to unlock execution scoring, post-workout reviews, and debrief quality.':
          'Exportiere den aktuellen Coach-Horizont in den Kalender, um Ausführungsbewertung, Nachbesprechungen nach dem Training und Debrief-Qualität freizuschalten.',
      'Failure mode radar': 'Radar für Fehlerbilder',
      'Fallback options': 'Ausweichoptionen',
      'Fantasy board is full. Remove one ticket before adding another.':
          'Das Fantasy-Board ist voll. Entferne ein Ticket, bevor du ein weiteres hinzufügst.',
      'Fetching nutrition data...': 'Ernährungsdaten werden geladen...',
      'Focus ladder': 'Fokus-Leiter',
      'Forge mission': 'Mission schmieden',
      'Freshness budget': 'Frische-Budget',
      'Freshness is a resource. The coach should show where it needs to be protected and where it is most likely to leak away.':
          'Frische ist eine Ressource. Der Coach soll zeigen, wo sie geschützt werden muss und wo sie am ehesten verloren geht.',
      'Friction map': 'Reibungskarte',
      'Fueling intervention': 'Verpflegungsmaßnahme',
      'Functional Age': 'Funktionelles Alter',
      'GAMEDAY PROTOCOL': 'WETTKAMPFTAG-PROTOKOLL',
      'Gallery': 'Galerie',
      'Gear': 'Ausrüstung',
      'Goal pressure alignment': 'Zieldruck-Abgleich',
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
      'If the day does not feel the way the plan expected, these are the next safest decisions.':
          'Wenn sich der Tag nicht so anfühlt, wie der Plan es erwartet hat, sind das die sichersten nächsten Entscheidungen.',
      'If you have any questions about these Terms of Service, please contact us through the app or email us at support@runcyra.com.':
          'Wenn du Fragen zu diesen Nutzungsbedingungen hast, kontaktiere uns über die App oder schreib uns an support@runcyra.com.',
      'If you have any questions about this Privacy Policy, please contact us through the app or email us at support@runcyra.com.':
          'Wenn du Fragen zu dieser Datenschutzerklärung hast, kontaktiere uns bitte über die App oder per E-Mail an support@runcyra.com.',
      'If-then rules': 'Wenn-dann-Regeln',
      'Illness flag': 'Krankheitsmarker',
      'Import Activities': 'Aktivitäten importieren',
      'Improve': 'Verbessern',
      'Information We Collect': 'Daten, die wir erheben',
      'Injury-sensitive mode': 'Verletzungssensibler Modus',
      'Intellectual Property': 'Geistiges Eigentum',
      'Intensity distribution': 'Intensitätsverteilung',
      'Intensity ladder': 'Intensitäts-Leiter',
      'Introduction': 'Einführung',
      'Key Concepts': 'Schlüsselkonzepte',
      'Key session map': 'Karte der Schlüsseleinheiten',
      'LANE': 'BAHN',
      'Lanes & Signals': 'Bahnen & Signale',
      'Last updated: April 2026': 'Zuletzt aktualisiert: April 2026',
      'Launch': 'Starten',
      'Level A Supplement Library': 'Supplement-Bibliothek Level A',
      'Limitation of Liability': 'Haftungsbeschränkung',
      'Load distribution': 'Belastungsverteilung',
      'Load honesty': 'Ehrlichkeit der Belastung',
      'Log': 'Eintragen',
      'Log Activity': 'Aktivität erfassen',
      'Log what actually happened so the coach can judge execution quality and adapt the next week more intelligently.':
          'Trage ein, was wirklich passiert ist, damit der Coach die Ausführungsqualität bewerten und die nächste Woche klüger anpassen kann.',
      'Main contributors': 'Hauptfaktoren',
      'Manual': 'Manuell',
      'Map Conquest': 'Karteneroberung',
      'Map conquest contribution': 'Beitrag zur Karteneroberung',
      'Meet Calendar': 'Wettkampfkalender',
      'Meet Radar': 'Wettkampf-Radar',
      'Meet Radar turns raw leaderboard rows into a quick venue briefing so the athletics tab feels alive, recent, and worth reopening.':
          'Meet Radar verwandelt rohe Bestenlisten-Zeilen in ein kurzes Venue-Briefing, damit sich der Leichtathletik-Tab lebendig, aktuell und wieder öffnenswert anfühlt.',
      'Micro-cycle verdict': 'Mikrozyklus-Urteil',
      'Micronutrient Optimization': 'Mikronährstoff-Optimierung',
      'Minimum effective week': 'Minimal wirksame Woche',
      'Minutes': 'Minuten',
      'Mission Pressure': 'Missionsdruck',
      'Morning': 'Morgen',
      'Next best actions': 'Nächste beste Schritte',
      'Next move': 'Nächster Schritt',
      'No activities yet.': 'Noch keine Aktivitäten.',
      'No activity stream available yet':
          'Noch kein Aktivitäts-Stream verfügbar',
      'No equipment': 'Keine Ausrüstung',
      'No fantasy tickets drafted yet. Start with one leader and one watchlist-backed athlete so the board has both safety and tension.':
          'Noch keine Fantasy-Tickets gedraftet. Starte mit einem Leader und einem Athleten von deiner Watchlist, damit das Board Sicherheit und Spannung hat.',
      'No hard work planned today. Keep movement easy and let recovery do the real work.':
          'Heute steht keine harte Arbeit an. Halte die Bewegung locker und lass die Regeneration die eigentliche Arbeit machen.',
      'No meets matching filters found.':
          'Keine Wettkämpfe gefunden, die den Filtern entsprechen.',
      'No route found in the imported file':
          'In der importierten Datei wurde keine Route gefunden',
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
      'Glucose & Glycemic Response': 'Glukose & glykämische Reaktion',
      'Nutrition saved and added to Library!':
          'Ernährung gespeichert und zur Bibliothek hinzugefügt!',
      'Obnovit': 'Aktualisieren',
      'Open Event Hub': 'Event-Hub öffnen',
      'Open athlete': 'Athlet öffnen',
      'Open athletics': 'Leichtathletik öffnen',
      'Open challenge forge': 'Challenge-Schmiede öffnen',
      'Open creator mode': 'Creator-Modus öffnen',
      'Open full readout': 'Vollständige Auswertung öffnen',
      'Open game': 'Spiel öffnen',
      'Open module': 'Modul öffnen',
      'Open share cards': 'Teilen-Karten öffnen',
      'Open training': 'Training öffnen',
      'Outdoor': 'Freiluft',
      'Outdoor sessions should visibly move the season map, not disappear after upload.':
          'Outdoor-Einheiten sollten die Saisonkarte sichtbar bewegen und nicht nach dem Upload verschwinden.',
      'Overlay Studio': 'Overlay-Studio',
      'PERFORMANCE FOCUS': 'LEISTUNGSFOKUS',
      'PERFORMANCE NUTRITION EDUCATION': 'WISSEN ZUR LEISTUNGSERNÄHRUNG',
      'PHASE GOAL': 'PHASENZIEL',
      'Pain flag': 'Schmerzmarker',
      'Performance Card': 'Leistungskarte',
      'Performance Chart': 'Leistungsdiagramm',
      'Performance Ladder': 'Leistungsleiter',
      'Periodization Module': 'Periodisierungsmodul',
      'Personal Records': 'Persönliche Rekorde',
      'Phase exit criteria': 'Ausstiegskriterien der Phase',
      'Phase fit': 'Passung zur Phase',
      'Phase guardrails': 'Leitplanken der Phase',
      'Plan stability': 'Planstabilität',
      'Post-session readout': 'Auswertung nach der Einheit',
      'Priority race': 'Prioritätswettkampf',
      'Priority stack': 'Prioritäten-Stack',
      'Pro coach roadmap': 'Pro-Coach-Roadmap',
      'Progress': 'Fortschritt',
      'Progress snapshot': 'Fortschritts-Momentaufnahme',
      'Progression timeline': 'Zeitleiste der Progression',
      'Quick symptom logging': 'Symptome schnell erfassen',
      'Quick take': 'Kurzfazit',
      'Quick-add amount updated in Library.':
          'Menge für das Schnell-Hinzufügen in der Bibliothek aktualisiert.',
      'READINESS': 'BEREITSCHAFT',
      'RECOMMENDED WORKOUTS': 'EMPFOHLENE WORKOUTS',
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
      'Readiness Breakdown': 'Readiness-Aufschlüsselung',
      'Readiness check-in': 'Readiness-Check-in',
      'Readiness decay risk': 'Risiko sinkender Bereitschaft',
      'Readiness windows': 'Bereitschaftsfenster',
      'Recipe ingredients': 'Zutaten des Rezepts',
      'Recommended Stacks': 'Empfohlene Stacks',
      'Recovery Alerts': 'Regenerations-Warnungen',
      'Recovery confidence': 'Konfidenz der Regeneration',
      'Recovery contour': 'Regenerations-Kontur',
      'Recovery ladder': 'Regenerationsleiter',
      'Recovery protocol': 'Regenerationsprotokoll',
      'Rekordy': 'Rekorde',
      'Remove route': 'Route entfernen',
      'Replan confidence': 'Vertrauen in die Neuplanung',
      'Replan watch': 'Umplanungs-Überwachung',
      'Resource allocation': 'Ressourcenverteilung',
      'Rest or very light movement. Keep the day clean and let freshness come back.':
          'Ruhe oder sehr lockere Bewegung. Halte den Tag sauber und lass die Frische zurückkommen.',
      'Retry': 'Erneut versuchen',
      'Risk alerts': 'Risikowarnungen',
      'Rival Pressure': 'Rivalendruck',
      'Route imported successfully': 'Route erfolgreich importiert',
      'Route overlay': 'Routen-Overlay',
      'SELECT DISCIPLINE': 'DISZIPLIN WÄHLEN',
      'START LIST': 'STARTLISTE',
      'Satellite': 'Satellit',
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
      'Scan Food Barcode': 'Lebensmittel-Barcode scannen',
      'Season Journey': 'Saisonreise',
      'Season context': 'Saison-Kontext',
      'Season roadmap': 'Saison-Fahrplan',
      'Select Duration': 'Dauer wählen',
      'Select activities to import': 'Aktivitäten zum Importieren auswählen',
      'Selected splits': 'Ausgewählte Splits',
      'Serving Definition': 'Portionsdefinition',
      'Session cost map': 'Kostenkarte der Einheiten',
      'Share a clean spotlight card so athletics feels like a story worth passing on, not only browsing.':
          'Teile eine klare Spotlight-Karte, damit sich Leichtathletik wie eine Geschichte anfühlt, die man weitergibt, und nicht nur durchblättert.',
      'Shareable athlete cards': 'Teilbare Athleten-Karten',
      'Short signals worth your attention before you compare longer trends.':
          'Kurze Signale, die deine Aufmerksamkeit verdienen, bevor du längere Trends vergleichst.',
      'Signal blind spots': 'Blinde Flecken im Signal',
      'Signals to carry forward': 'Signale, die du mitnehmen solltest',
      'Sledovat reklamu (+3 starty)': 'Werbung ansehen (+3 Starts)',
      'Sleep Need': 'Schlafbedarf',
      'Sleep Timing Coach': 'Schlaf-Timing-Coach',
      'Social Hub': 'Social Hub',
      'Sources': 'Quellen',
      'Split cues': 'Split-Hinweise',
      'Splits': 'Splits',
      'Stimulus coverage': 'Reizabdeckung',
      'Strain Target': 'Belastungsziel',
      'Strategic patience': 'Strategische Geduld',
      'Streaks with meaning': 'Serien mit Bedeutung',
      'Stress balance': 'Belastungsbilanz',
      'Strict low-fiber, high carb sequence (10g/kg BW) to saturate muscle glycogen stores.':
          'Strikte ballaststoffarme, kohlenhydratreiche Sequenz (10g/kg BW) zur Sättigung der Muskelglykogenspeicher.',
      'Success markers': 'Erfolgsmarker',
      'Support bottleneck': 'Support-Engpass',
      'Support pressure': 'Druck der Unterstützung',
      'TRAINING': 'TRAINING',
      'TRAINING STORY': 'TRAININGSGESCHICHTE',
      'Tap a module for a practical deep dive (key concepts, numbers to remember, and action steps).':
          'Tippe auf ein Modul für einen praktischen Deep Dive (Kernkonzepte, Zahlen zum Merken und konkrete Schritte).',
      'Tap the chart to inspect each point.':
          'Tippe auf das Diagramm, um die einzelnen Punkte anzusehen.',
      'Taper shield': 'Taper-Schild',
      'Target goals updated!': 'Zielvorgaben aktualisiert!',
      'Termination': 'Beendigung',
      'Terrain': 'Gelände',
      'The App and its original content, features, and functionality are owned by RUNCYRA and are protected by international copyright, trademark, and other intellectual property laws. You retain ownership of any data you submit to the App.':
          'Die App sowie ihre ursprünglichen Inhalte, Funktionen und Funktionalitäten sind Eigentum von RUNCYRA und durch internationale Urheberrechts-, Markenrechts- und sonstige Gesetze zum Schutz geistigen Eigentums geschützt. Das Eigentum an allen Daten, die du in der App übermittelst, bleibt bei dir.',
      'The App may integrate with third-party services like Strava. Your use of these services is subject to their respective terms and privacy policies. We are not responsible for the content, practices, or availability of any third-party services.':
          'Die App kann mit Diensten Dritter wie Strava integriert werden. Deine Nutzung dieser Dienste unterliegt deren jeweiligen Bedingungen und Datenschutzrichtlinien. Wir sind nicht verantwortlich für Inhalte, Praktiken oder Verfügbarkeit von Diensten Dritter.',
      'The biggest drivers versus the previous meaningful synced day.':
          'Die größten Treiber im Vergleich zum letzten aussagekräftigen synchronisierten Tag.',
      'The coach should make it obvious what matters most right now instead of treating every recommendation as equally urgent.':
          'Der Coach sollte klar zeigen, was gerade am wichtigsten ist, statt jede Empfehlung als gleich dringend zu behandeln.',
      'The coach should show what it knows, what it is inferring, and what would make the decision sharper.':
          'Der Coach sollte zeigen, was er weiß, was er ableitet und was die Entscheidung schärfer machen würde.',
      'The dashboard is connected, but it still needs a few usable Apple Health samples before today can be scored well.':
          'Das Dashboard ist verbunden, braucht aber noch ein paar brauchbare Apple-Health-Werte, bevor der heutige Tag sauber bewertet werden kann.',
      'The point of this board is not generic sharing. It gives the athlete a short list of outputs that already have narrative tension, useful proof, and a next move.':
          'Bei diesem Board geht es nicht um generisches Teilen. Es gibt dem Athleten eine kurze Liste von Ergebnissen, die bereits narrative Spannung, brauchbare Belege und einen nächsten Schritt haben.',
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
      'These rules make the coach easier to use under pressure, because the response is already decided before the moment gets noisy.':
          'Diese Regeln machen den Coach unter Druck einfacher nutzbar, weil die Reaktion schon feststeht, bevor der Moment hektisch wird.',
      'Third-Party Integrations': 'Integrationen von Drittanbietern',
      'Third-Party Services': 'Dienste von Drittanbietern',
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
      'This ring is meant to make the trend readable in one glance first, then explain the number on tap.':
          'Dieser Ring soll den Trend zuerst auf einen Blick lesbar machen und die Zahl dann beim Antippen erklären.',
      'This will permanently delete this training session.':
          'Diese Trainingseinheit wird endgültig gelöscht.',
      'To the maximum extent permitted by law, RUNCYRA shall not be liable for any indirect, incidental, special, consequential, or punitive damages, or any loss of profits or revenues, or loss of data arising out of your use or inability to use the App.':
          'Soweit gesetzlich zulässig, haftet RUNCYRA nicht für indirekte, zufällige, besondere, Folge- oder Strafschäden, für entgangene Gewinne oder Einnahmen oder für Datenverluste, die sich aus deiner Nutzung oder der Unmöglichkeit der Nutzung der App ergeben.',
      'Tomorrow preview': 'Vorschau auf morgen',
      'Total': 'Gesamt',
      'Training Calendar': 'Trainingskalender',
      'Training identity': 'Trainingsidentität',
      'Training load is high (>75%). Risk of injury elevated. Consider a Recovery session.':
          'Trainingsbelastung ist hoch (>75%). Verletzungsrisiko erhöht. Erwäge eine Recovery-Einheit.',
      'Traveling to start': 'Unterwegs zum Start',
      'Body hotspots': 'Körper-Hotspots',
      'High volume': 'Hohes Volumen',
      'Standard workout': 'Standardtraining',
      'Rest day': 'Ruhetag',
      'Enter a number greater than 0 for {field}{unit}.':
          'Geben Sie eine Zahl größer als 0 für {field}{unit} ein.',
      'Enter a value between 0 and {max} for {field}{unit}.':
          'Geben Sie einen Wert zwischen 0 und {max} für {field}{unit} ein.',
      'Enter 0 or a positive number for {field}{unit}.':
          'Geben Sie 0 oder eine positive Zahl für {field}{unit} ein.',
      'Enter a whole number between {min} and {max} for {field}{unit}.':
          'Geben Sie eine ganze Zahl zwischen {min} und {max} für {field}{unit} ein.',
      'Enter pace as mm:ss between 1:00 and 10:00.':
          'Geben Sie das Tempo als mm:ss zwischen 1:00 und 10:00 ein.',
      'Enter a valid time greater than 0 (e.g. 10.45 or 4:18.20) in {unit}.':
          'Geben Sie eine gültige Zeit größer als 0 (z. B. 10.45 oder 4:18.20) in {unit} ein.',
      'Enter a valid number greater than 0 (e.g. 7.85) in {unit}.':
          'Geben Sie eine gültige Zahl größer als 0 (z. B. 7.85) in {unit} ein.',
      'Max heart rate must be greater than or equal to average heart rate.':
          'Die maximale Herzfrequenz muss größer oder gleich der durchschnittlichen sein.',
      'Race result': 'Rennergebnis',
      'Exporting bio-aura': 'Bio-Aura wird exportiert',
      'Trend': 'Trend',
      'Try again': 'Erneut versuchen',
      'Use this for cold, fever, systemic symptoms, or feeling clearly unwell.':
          'Nutze das bei Erkältung, Fieber, systemischen Symptomen oder wenn du dich deutlich unwohl fühlst.',
      'Use this when there is a mechanical issue, not just normal fatigue.':
          'Nutze das, wenn ein mechanisches Problem vorliegt, nicht nur normale Müdigkeit.',
      'User Accounts': 'Nutzerkonten',
      'VO2MAX ESTIMATE': 'VO2MAX-SCHÄTZUNG',
      'VO2 Max Estimate': 'VO2max-Schätzung',
      'Heart Rate Zones': 'Herzfrequenzzonen',
      'Pace Zones': 'Pace-Zonen',
      'Power Zones': 'Leistungszonen',
      'Speed Zones': 'Geschwindigkeitszonen',
      'Running Power Zones': 'Lauf-Leistungszonen',
      'Cycling Power Zones': 'Rad-Leistungszonen',
      'View all': 'Alle anzeigen',
      'WIND-AIDED': 'WINDUNTERSTÜTZT',
      'Waiting for enough synced data':
          'Warten auf ausreichend synchronisierte Daten',
      'Waiting for signal': 'Warte auf Signal',
      'We may integrate with third-party services like Strava. These services have their own privacy policies, and we encourage you to review them. We are not responsible for the privacy practices of any third-party services.':
          'Wir binden möglicherweise Dienste von Drittanbietern wie Strava ein. Diese Dienste haben ihre eigenen Datenschutzrichtlinien, und wir empfehlen dir, sie zu lesen. Für die Datenschutzpraktiken von Drittanbieterdiensten sind wir nicht verantwortlich.',
      'We may terminate or suspend your access to the App immediately, without prior notice, for any reason, including breach of these Terms. Upon termination, your right to use the App will cease.':
          'Wir können deinen Zugang zur App jederzeit und ohne vorherige Ankündigung beenden oder sperren, aus jedem Grund, einschließlich eines Verstoßes gegen diese Bedingungen. Mit der Beendigung erlischt dein Recht, die App zu nutzen.',
      'We may update this Privacy Policy from time to time. We will notify you of any changes by posting the new policy in the app and updating the "Last updated" date.':
          'Wir können diese Datenschutzerklärung von Zeit zu Zeit aktualisieren. Über Änderungen informieren wir dich, indem wir die neue Fassung in der App veröffentlichen und das Datum "Zuletzt aktualisiert" anpassen.',
      'We reserve the right to modify these Terms at any time. We will notify you of significant changes by posting the updated terms in the App. Your continued use of the App after such modifications constitutes your acceptance of the modified terms.':
          'Wir behalten uns das Recht vor, diese Bedingungen jederzeit zu ändern. Über wesentliche Änderungen informieren wir dich, indem wir die aktualisierten Bedingungen in der App veröffentlichen. Wenn du die App nach solchen Änderungen weiter nutzt, akzeptierst du damit die geänderten Bedingungen.',
      'Week volatility': 'Wochenvolatilität',
      'Weekly Review': 'Wochenrückblick',
      'Weekly architecture': 'Wochenarchitektur',
      'Weekly strategy memo': 'Wöchentliches Strategie-Memo',
      'What To Do Today': 'Was heute zu tun ist',
      'What it means now': 'Was das jetzt bedeutet',
      'What the effort means': 'Was die Anstrengung bedeutet',
      'What to do': 'Was zu tun ist',
      'What to log next': 'Was du als Nächstes erfassen solltest',
      'What today should look like, and how the next 6 days are likely to evolve if you follow the coach cleanly.':
          'Wie der heutige Tag aussehen sollte und wie sich die nächsten 6 Tage voraussichtlich entwickeln, wenn du dem Coach sauber folgst.',
      'Why The Score Moved': 'Warum Sich Der Score Bewegt Hat',
      'Workout analysis': 'Trainingsanalyse',
      'YOU': 'DU',
      'Your Rights': 'Deine Rechte',
      'Zone snapshot': 'Zonen-Snapshot',
      'entries': 'Einträge',
      'profile level': 'Profilstufe',
      'session slots': 'Trainingsslots',
      'tier': 'Stufe',
      '⚡ FIRED UP': '⚡ VOLL AUFGEDREHT',
      '🔥 HOT': '🔥 HOT',
      'Pin': 'Anheften',
      'Unpin': 'Lösen',
      'Cycle focus discipline': 'Fokusdisziplin wechseln',
      'Previous workout': 'Vorheriges Training',
      'Next workout': 'Nächstes Training',
      'Decrease hours': 'Stunden verringern',
      'Increase hours': 'Stunden erhöhen',
      'Decrease minutes': 'Minuten verringern',
      'Increase minutes': 'Minuten erhöhen',
      // Second localisation wave.
      '(YOU)': '(DU)',
      '+100 GET': '+100 GET',
      '100% feature engagement! All registered features have active usage logs.':
          '100% Feature-Nutzung! Alle registrierten Features haben aktive Nutzungsprotokolle.',
      '19:35 min (3:55/km)': '19:35 min (3:55/km)',
      '9:16 Story Studio': '9:16 Story Studio',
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
      'ACHIEVEMENTS': 'ERFOLGE',
      'ACTIVE': 'AKTIV',
      'AI Shadow Duel': 'KI-Schattenduell',
      'AKCE': 'AKTIONEN',
      'ANALYTICS & PRODUCT HEALTH': 'ANALYSEN & PRODUKTZUSTAND',
      'Academy lesson marked as mastered.':
          'Akademie-Lektion als gemeistert markiert.',
      'Academy progress should stay tied to real-world evidence instead of drifting into theory.':
          'Der Fortschritt in der Akademie muss an reale Belege gebunden bleiben und darf nicht in Theorie abdriften.',
      'Accent Color': 'Akzentfarbe',
      'Accountability Coach': 'Verbindlichkeits-Coach',
      'Active protocol cleared.': 'Aktives Protokoll gelöscht.',
      'Adaptive Alerts': 'Adaptive Warnungen',
      'Adaptive Setup': 'Adaptives Setup',
      'Add': 'Hinzufügen',
      'Add ingredients with an exact amount so this can be logged fast later.':
          'Füge Zutaten mit exakter Menge hinzu, damit du das später schnell erfassen kannst.',
      'Alert Routing': 'Alarm-Routing',
      'All types': 'Alle Typen',
      'Athlete Card': 'Athletenkarte',
      'Athlete Profile': 'Athletenprofil',
      'Athlete card sharing was dismissed.':
          'Das Teilen der Athletenkarte wurde abgebrochen.',
      'Away for ': 'Abwesend für ',
      'BACKGROUND SYNC QUEUE MONITOR':
          'MONITOR DER HINTERGRUND-SYNC-WARTESCHLANGE',
      'BPM': 'BPM',
      'Build meals that are actually good.':
          'Stell Mahlzeiten zusammen, die wirklich gut sind.',
      'Build your own operating system': 'Bau dir dein eigenes Betriebssystem',
      'CALCULATED COMPARISON': 'BERECHNETER VERGLEICH',
      'CGM disconnected': 'CGM getrennt',
      'CLOSE': 'SCHLIESSEN',
      'CNS: ': 'ZNS: ',
      'COACH': 'COACH',
      'COACH ANALYSIS': 'COACH-ANALYSE',
      'COACH FEEDBACK': 'COACH-FEEDBACK',
      'COMPETITION TYPE': 'WETTKAMPFTYP',
      'COPY & SHARE': 'KOPIEREN & TEILEN',
      'CORE SYSTEM CONNECTIVITY': 'KONNEKTIVITÄT DES KERNSYSTEMS',
      'CRIT': 'CRIT',
      'CYBER DECK: SYSTEM HEALTH': 'CYBER DECK: SYSTEMZUSTAND',
      'Cena': 'Preis',
      'Cena kompletu': 'Preis des Sets',
      'Challenge Control Center': 'Steuerzentrale für Challenges',
      'Challenges that steer behaviour, not just celebrate it.':
          'Challenges, die Verhalten steuern, statt es nur zu feiern.',
      'Choose a sensor path. This app uses CGM as a trust multiplier for meal decoding, not just as another raw graph.':
          'Wähle einen Sensorpfad. Diese App nutzt CGM als Vertrauensmultiplikator beim Entschlüsseln von Mahlzeiten, nicht als weiteren Rohdatengraphen.',
      'Choose the right alert force, not just the right alert topic.':
          'Wähle die richtige Stärke der Benachrichtigung, nicht nur das richtige Thema.',
      'Clear': 'Löschen',
      'Moderate': 'Mittel',
      'no data': 'keine Daten',
      'Your cells excelled this week! Mitochondrial respiration ran at full capacity and Zone 2 lipid oxidation dominated as your energy substrate, building a rock-solid endurance base.':
          'Deine Zellen haben diese Woche geglänzt! Mitochondrien arbeiteten voll und Zone-2-Stoffwechsel baute eine starke Basis auf.',
      'A week of pure fire! Muscle oxygenation SmO2 dipped into anaerobic depletion during intervals, building raw muscular power and lactate tolerance.':
          'Eine Woche voller Power! Die Muskeloxygenierung sank in Intervallen tief und steigerte deine Laktattoleranz.',
      'Masterful balance and deep recovery. Focused coherent HRV breathing and active recovery kept your HPA stress axis balanced and your nervous system calm.':
          'Meisterhafte Balance und tiefe Erholung. Atemfeedback und aktive Regeneration hielten das Nervensystem ruhig.',
      'Total command over clan territories! You captured 14 new city districts, won AR geolocation battles, and scored record guild points.':
          'Volle Kontrolle über die Clan-Gebiete! 14 neue Viertel erobert und Rekord-Gildenpunkte erzielt.',
      'Weekly Bio-Aura': 'Wöchentliche Bio-Aura',
      'Generate a visual summary of your weekly physiological identity. Your glowing plasma bio-aura is built to stand out on social feeds.':
          'Erstelle eine visuelle Übersicht deiner wöchentlichen Identität. Die leuchtende Plasma-Aura sticht in sozialen Feeds hervor.',
      'EXPORTING BIO-AURA: {percent}%': 'BIO-AURA WIRD EXPORTIERT: {percent}%',
      'Aura saved for Instagram!': 'Aura für Instagram gespeichert!',
      'PULSING PLASMA AURA (WRAPPED STYLE)':
          'PULSIERENDE PLASMA-AURA (WRAPPED-STIL)',
      'WEEKLY PHYSIOLOGICAL IDENTITY:': 'WÖCHENTLICHE PHYSIOLOGIE-IDENTITÄT:',
      'BEAST': 'BESTIE',
      'STORM': 'STURM',
      'FLOW': 'FLOW',
      'SOVEREIGN': 'HERRSCHER',
      'WEEKLY AURA SUMMARY': 'WÖCHENTLICHE AURA-ZUSAMMENFASSUNG',
      'PLASMA PULSE SPEED': 'PLASMA-PULSGESCHWINDIGKEIT',
      'AURA GLOW INTENSITY': 'AURA-LEUCHTINTENSITÄT',
      'VIRAL WATERMARK & REFERRAL QR': 'WASSERZEICHEN & EMPFEHLUNGS-QR',
      'SHARE BIO-AURA TO INSTAGRAM STORIES':
          'BIO-AURA IN INSTAGRAM STORIES TEILEN',
      'Thanks for sharing on social feeds. Your cells received an energy boost!':
          'Danke fürs Teilen! Deine Zellen haben einen Energieschub erhalten!',
      'CLOSE MATRIX': 'MATRIX SCHLIESSEN',
      'Enter a whole number between 101 and 249 bpm.':
          'Gib eine ganze Zahl zwischen 101 und 249 bpm ein.',
      'Enter a whole number between 31 and 119 bpm.':
          'Gib eine ganze Zahl zwischen 31 und 119 bpm ein.',
      'Resting HR must be lower than Max HR.':
          'Der Ruhepuls muss niedriger als der Maximalpuls sein.',
      'Enter a whole number between 40 and 400 mg/dL.':
          'Gib eine ganze Zahl zwischen 40 und 400 mg/dL ein.',
      'Enter a positive amount between 0.1 and 10000 {unit}.':
          'Gib eine positive Menge zwischen 0,1 und 10000 {unit} ein.',
      'Enter a recipe name (e.g., Post-run smoothie).':
          'Gib einen Rezeptnamen ein (z. B. Post-Run-Smoothie).',
      'Add at least one ingredient before saving.':
          'Füge vor dem Speichern mindestens eine Zutat hinzu.',
      'Enter a model name (e.g., Vaporfly 3).':
          'Gib einen Modellnamen ein (z. B. Vaporfly 3).',
      'Expand sheet': 'Ansicht erweitern',
      'Collapse sheet': 'Ansicht reduzieren',
      'Close sheet': 'Ansicht schließen',
      'Active Recovery': 'Aktive Erholung',
      'HEEL': 'FERSE',
      'Interval phase progress': 'Intervallphasen-Fortschritt',
      'month': 'Monat',
      'Runner started workout (waiting to exit privacy zone)...':
          'Läufer hat das Training gestartet (wartet auf Verlassen der Privatzonen)...',
      'Privacy protection active': 'Datenschutz aktiv',
      '{label} sent!': '{label} gesendet!',
      'Live tracking actions': 'Live-Tracking-Aktionen',
      'ideal': 'ideal',
      'Compare with another workout': 'Mit anderem Training vergleichen',
      'You need at least one other workout in your log to compare.':
          'Du brauchst mindestens ein weiteres Training zum Vergleichen.',
      'The closest matching workouts are sorted at the top.':
          'Die ähnlichsten Trainings stehen oben.',
      'Overlay save was cancelled.': 'Speichern des Overlays abgebrochen.',
      'Overlay sharing was cancelled.': 'Teilen des Overlays abgebrochen.',
      'Overlay sharing failed: {error}':
          'Teilen des Overlays fehlgeschlagen: {error}',
      'Overlay is not ready yet.': 'Overlay ist noch nicht bereit.',
      'Failed to render PNG.': 'PNG konnte nicht gerendert werden.',
      'Overlay saved to Photos.': 'Overlay in Fotos gespeichert.',
      'Overlay saved to {path}': 'Overlay gespeichert unter {path}',
      'Download a PNG for the whole activity, route map, or a combined overlay with selected splits.':
          'Lade ein PNG für die gesamte Aktivität, die Route oder ein Overlay mit gewählten Splits herunter.',
      'Light text': 'Heller Text',
      'White': 'Weiß',
      'Black': 'Schwarz',
      'Font size': 'Schriftgröße',
      'Column count': 'Spaltenanzahl',
      'Clean route overlay for sharing': 'Sauberes Routen-Overlay zum Teilen',
      'Turn the activity into a shareable story card for Instagram, WhatsApp, or camera roll.':
          'Verwandle die Aktivität in eine teilbare Story-Karte für Instagram, WhatsApp oder Fotos.',
      'Highly demanding endurance stimulus':
          'Sehr anspruchsvoller Ausdauerreiz',
      'Optimal aerobic capacity development':
          'Optimaler Aufbau der aeroben Kapazität',
      'Aerobic base maintenance': 'Erhalt der aeroben Grundlage',
      'COMPLETED DISTANCE': 'ZURÜCKGELEGTE DISTANZ',
      'Moving time: {time}': 'Bewegungszeit: {time}',
      'Total: {time}': 'Gesamt: {time}',
      'Best: {pace}': 'Beste: {pace}',
      'Even pace': 'Gleichmäßiges Tempo',
      'Effort: {rpe}/10': 'Anstrengung: {rpe}/10',
      'Elevation gain': 'Anstieg',
      'POWER': 'LEISTUNG',
      'CADENCE & LOAD': 'KADENZ & BELASTUNG',
      'Cardiovascular load': 'Kardiovaskuläre Belastung',
      'Recommended recovery: {hours} hours':
          'Empfohlene Erholung: {hours} Stunden',
      'BIOMECHANICS & GAIT ANALYSIS': 'BIOMECHANIK & LAUFANALYSE',
      'Biometric breakdown of ground contact time, vertical oscillation, and landing impact pressure based on your run.':
          'Biometrische Auswertung von Bodenkontaktzeit, vertikaler Oszillation und Aufprallbelastung.',
      'MIDFOOT': 'MITTELFUSS',
      'FOREFOOT': 'VORFUSS',
      'GROUND CONTACT TIME (GCT)': 'BODENKONTAKTZEIT (GCT)',
      'VERTICAL OSCILLATION': 'VERTIKALE OSZILLATION',
      'Center-of-mass bounce height': 'Schwerpunkt-Hubhöhe',
      'FLIGHT RATIO': 'FLUGVERHÄLTNIS',
      'Flight time vs stance time': 'Flugzeit zu Standzeit',
      'Limb loading symmetry': 'Symmetrie der Beinbelastung',
      'COACH BIOMECHANICAL ASSESSMENT': 'BIOMECHANISCHE TRAINERBEWERTUNG',
      'Heel-strike generates a sharp initial impact transient that travels through the knees and hips toward the spine, limiting elastic energy return. Shorten your stride slightly, raise cadence toward 176+ spm, and land closer under your center of mass for a smoother midfoot transition.':
          'Fersenlauf erzeugt eine starke initiale Stoßwelle über Knie und Hüfte. Verkürze den Schritt leicht, erhöhe die Kadenz auf 176+ spm und lande näher unter dem Schwerpunkt.',
      'Midfoot-strike is biomechanically the most efficient! It markedly lowers braking forces on landing and distributes impact evenly across the calf, Achilles tendon, and arch, maximizing stretch-shortening elastic recoil and conserving energy on longer runs.':
          'Mittelfußlauf ist biomechanisch am effizientesten: geringere Bremskräfte, gleichmäßige Lastverteilung und bessere elastische Rückfederung.',
      'Forefoot-strike is typical of sprinters and fast runners. It unloads the knees significantly but places high stress on the Achilles tendon and calves. On long runs it can cause early calf fatigue or cramping; maintain ankle mobility and balance load with stretching.':
          'Vorfußlauf entlastet die Knie, belastet jedoch Achillessehne und Waden stark. Achte auf Sprunggelenksmobilität und Dehnung.',
      'Export summary, route, and splits as PNG.':
          'Zusammenfassung, Route und Splits als PNG exportieren.',
      'Select at least one split': 'Wähle mindestens einen Split',
      '{selected} of {total} splits in one PNG':
          '{selected} von {total} Splits in einem PNG',
      'Select at least one split to export the split overlay.':
          'Wähle mindestens einen Split für den Export des Split-Overlays.',
      '{label} · {count} splits': '{label} · {count} Splits',
      'METABOLIC PROFILE & VENTILATION': 'STOFFWECHSELPROFIL & VENTILATION',
      'Insufficient data for threshold analysis':
          'Unzureichende Daten für Schwellenanalyse',
      'This run does not contain enough continuous heart rate and pace telemetry to reliably estimate virtual VT1/VT2 ventilatory thresholds and substrate oxidation.':
          'Dieser Lauf enthält nicht genug kontinuierliche Herzfrequenz- und Tempotelemetrie für VT1/VT2.',
      'Run graded VT1/VT2 metabolic test':
          'Stufen-Stoffwechseltest VT1/VT2 starten',
      'Spiroergometry & Substrates': 'Spiroergometrie & Substrate',
      'SUBSTRATE OXIDATION DURING RUN': 'SUBSTRATVERBRENNUNG WÄHREND DES LAUFS',
      '{grams} g fat': '{grams} g Fett',
      'TIME IN VENTILATORY ZONES': 'ZEIT IN VENTILATIONSZONEN',
      'Mixed zone': 'Mischzone',
      'Glycolytic': 'Glykolytisch',
      'Workout text': 'Trainingstext',
      'Please enter workout text.': 'Bitte gib einen Trainingstext ein.',
      'Please enter a name.': 'Bitte gib einen Namen ein.',
      'Please enter a power value.': 'Bitte gib einen Leistungswert ein.',
      'Please enter a performance value.': 'Bitte gib einen Leistungswert ein.',
      'Please enter plan text.': 'Bitte gib einen Plantext ein.',
      'Please enter a plan title.': 'Bitte gib einen Plantitel ein.',
      'Edit workout title': 'Trainingstitel bearbeiten',
      'Workout title': 'Trainingstitel',
      'Please enter a workout title.': 'Bitte gib einen Trainingstitel ein.',
      'Build name': 'Build-Name',
      'Please enter a build name.': 'Bitte gib einen Build-Namen ein.',
      'Please enter a route name.': 'Bitte gib einen Routennamen ein.',
      'Pan map': 'Karte verschieben',
      'Pan north': 'Nach Norden verschieben',
      'Pan south': 'Nach Süden verschieben',
      'Pan east': 'Nach Osten verschieben',
      'Pan west': 'Nach Westen verschieben',
      'Pan up': 'Nach oben verschieben',
      'Pan down': 'Nach unten verschieben',
      'Pan left': 'Nach links verschieben',
      'Pan right': 'Nach rechts verschieben',
      'Sticker export': 'Sticker-Export',
      'Running tools': 'Laufwerkzeuge',
      'Strength workout history': 'Krafttrainingsverlauf',
      'Log exercise set': 'Satz eintragen',
      'Voice coach': 'Sprachcoach',
      'Add exercise': 'Übung hinzufügen',
      'Day details': 'Tagesdetails',
      'Import preview': 'Importvorschau',
      'Edit volume goal': 'Volumenziel bearbeiten',
      'Workout review': 'Trainingsbewertung',
      'Upgrade details': 'Upgrade-Details',
      'Export to watch': 'Auf Uhr exportieren',
      'Edit workout day': 'Trainingstag bearbeiten',
      'Overlay studio': 'Overlay-Studio',
      'Achievement details': 'Erfolgsdetails',
      'Meet details': 'Wettkampfdetails',
      'Stats': 'Statistiken',
      '3D ballistic trajectory': '3D-Ballistikbahn',
      'Item details': 'Artikeldetails',
      'Loadout': 'Ausrüstung',
      'Rival details': 'Rivalendetails',
      'Build presets': 'Build-Vorlagen',
      'Start blocks': 'Startblöcke',
      'Athlete connected': 'Athlet verbunden',
      'Sport and bike type': 'Sport- und Fahrradtyp',
      'Route export options': 'Routenexport-Optionen',
      'Add food': 'Lebensmittel hinzufügen',
      'Climate hydration plan': 'Klima-Hydrationsplan',
      'Edit meal': 'Mahlzeit bearbeiten',
      'Education module': 'Lernmodul',
      'Add ingredient': 'Zutat hinzufügen',
      'Privacy zones': 'Datenschutzzonen',
      'Shoe rotation': 'Schuhrotation',
      'Streak wager': 'Serienwette',
      'Race predictor algorithm': 'Wettkampfprognose-Algorithmus',
      'Pace and split calculator': 'Tempo- und Split-Rechner',
      'Import workout': 'Training importieren',
      'Habit impact journal': 'Gewohnheitstagebuch',
      'Athlete connections': 'Athletenverbindungen',
      'Reel story export': 'Reel-Story-Export',
      'Workout share card': 'Trainings-Teilenkarte',
      'Run finisher share card': 'Lauf-Teilenkarte',
      'Territory share card': 'Gebiets-Teilenkarte',
      'Territory command': 'Gebietssteuerung',
      'Quick add distance': 'Distanz schnell hinzufügen',
      'Edit power zones': 'Leistungszonen bearbeiten',
      'Metabolic ramp test': 'Metabolischer Stufentest',
      'Shoe editor': 'Schuheditor',
      'Close pan controls': 'Verschiebesteuerung schließen',
      'Inspect territory at center': 'Gebiet in der Mitte prüfen',
      'Set privacy zone at map center': 'Datenschutzzone in Kartenmitte setzen',
      'Map location': 'Kartenposition',
      'Destination': 'Ziel',
      'Departure time': 'Abfahrtszeit',
      'No results found': 'Keine Ergebnisse gefunden',
      'Now': 'Jetzt',
      'Plan "{title}" added to calendar ({count} scheduled workouts)':
          'Plan „{title}“ zum Kalender hinzugefügt ({count} geplante Einheiten)',
      'Error saving plan: {error}': 'Fehler beim Speichern des Plans: {error}',
      'WORKOUT TYPE:': 'TRAININGSTYP:',
      'Easy Run': 'Lockerer Lauf',
      'Long Run': 'Langer Lauf',
      'Workout name': 'Trainingsname',
      'Decrease distance': 'Distanz verringern',
      'Increase distance': 'Distanz erhöhen',
      'Time (min)': 'Zeit (Min.)',
      'Decrease duration': 'Dauer verringern',
      'Increase duration': 'Dauer erhöhen',
      'Notes / Workout description': 'Notizen / Beschreibung',
      'Save day edits': 'Tagesänderungen speichern',
      'New running workout': 'Neues Lauftraining',
      '8 km easy run': '8 km lockerer Lauf',
      'Original scanned plan text': 'Originaler erkannter Plantext',
      'You can fix OCR errors from the photo and re-analyze the plan.':
          'OCR-Fehler aus dem Foto korrigieren und den Plan neu berechnen.',
      'Plan text': 'Plantext',
      'Re-analyze and recalculate': 'Neu analysieren und berechnen',
      'Rename plan': 'Plan umbenennen',
      'Plan title': 'Plantitel',
      'Focus: {focus}': 'Fokus: {focus}',
      'Show original text': 'Originaltext anzeigen',
      'WEEKLY SCHEDULE (TAP TO EDIT)': 'WOCHENPLAN (ZUM BEARBEITEN TIPPEN)',
      '+ Add another day to plan': '+ Weiteren Tag zum Plan hinzufügen',
      'Save to training calendar': 'Im Trainingskalender speichern',
      'TOTAL RUNNING': 'LAUFEN GESAMT',
      'RUNNING DAYS': 'LAUFTAGE',
      'Target: {dist}': 'Ziel: {dist}',
      'Structured interval phases:': 'Strukturierte Intervallphasen:',
      'Cooldown': 'Auslaufen',
      'Export error: {error}': 'Exportfehler: {error}',
      'Export intervals to watch': 'Intervalle auf Uhr exportieren',
      'Send {name} directly to Garmin Connect, COROS, or Apple Watch.':
          'Sende {name} direkt an Garmin Connect, COROS oder Apple Watch.',
      'For Forerunner, Fenix, Epix. Opens in Garmin Connect.':
          'Für Forerunner, Fenix, Epix. Öffnet in Garmin Connect.',
      'watchOS 10+ structured workout file.':
          'Strukturierte watchOS 10+ Trainingsdatei.',
      'For Pace, Apex, Vertix. Syncs via COROS app.':
          'Für Pace, Apex, Vertix. Sync über die COROS-App.',
      'Daily & Circadian Patterns': 'Tages- und zirkadiane Muster',
      'Chronotype': 'Chronotyp',
      'Owl': 'Eule',
      'Neutral': 'Neutral',
      'Shift Work': 'Schichtarbeit',
      'Rotating': 'Wechselschicht',
      'Night': 'Nacht',
      'Preferred Workout Time': 'Bevorzugte Trainingszeit',
      'Work Stress Score': 'Arbeitsstress-Wert',
      'Burnout alert': 'Burnout-Warnung',
      'Constraints & Flexibility': 'Einschränkungen & Flexibilität',
      'Number of Kids': 'Anzahl der Kinder',
      'Daily Commute (min)': 'Täglicher Arbeitsweg (Min.)',
      'Weekend Flexibility': 'Wochenend-Flexibilität',
      'Rigid schedule': 'Fester Zeitplan',
      'Highly flexible': 'Sehr flexibel',
      'Early Wakeup Willingness': 'Bereitschaft zum Frühaufstehen',
      'Willing': 'Bereit',
      'Double-Day Tolerance': 'Doppeltrainings-Toleranz',
      'Work Peaks & Travel': 'Arbeitsspitzen & Reisen',
      'Work Peak Periods': 'Arbeitsspitzenzeiten',
      'Travel Frequency': 'Reisehäufigkeit',
      'Frequent Jetlag Period': 'Häufige Jetlag-Phase',
      'Bad Sleep Days Per Week': 'Schlechte Schlafnächte pro Woche',
      'Weekly Auto Commute Hours': 'Wöchentliche Autofahrstunden',
      'Weekly Flight Hours': 'Wöchentliche Flugstunden',
      'Temporal Structures': 'Wochenstruktur',
      'Specific High-Work Days': 'Besonders arbeitsreiche Tage',
      'Specific Family Days': 'Familien-/Sozialtage',
      'Mandatory Rest Days': 'Pflichtruhetage',
      'Athletic Track Available': 'Laufbahn verfügbar',
      'Hills Nearby': 'Hügel in der Nähe',
      'Treadmill / Trainer Access': 'Laufband-/Trainerzugang',
      'Safe Routes Nearby': 'Sichere Strecken in der Nähe',
      'Sensitivities & Altitudes': 'Empfindlichkeiten & Höhe',
      'Seasonal Allergies': 'Saisonale Allergien',
      'Residence Altitude (m)': 'Wohnhöhe (m)',
      'Race Altitude (m)': 'Wettkampfhöhe (m)',
      'Preferences & Surface': 'Präferenzen & Untergrund',
      'Trail Technical Difficulty': 'Technische Trail-Schwierigkeit',
      'Fragile': 'Empfindlich',
      'Ultra-tank': 'Extrem robust',
      'Sprint Tolerance': 'Sprint-Toleranz',
      'Downhill Tolerance': 'Bergab-Toleranz',
      'Strength Tolerance': 'Krafttrainings-Toleranz',
      'Race Condition Readiness': 'Wettkampfbedingungen-Bereitschaft',
      'Race in Rain Readiness': 'Regen-Bereitschaft',
      'Race in Heat Readiness': 'Hitze-Bereitschaft',
      'Race in Wind Readiness': 'Wind-Bereitschaft',
      'Active / Past Injury Map': 'Aktuelle / frühere Verletzungen',
      'Ankle History': 'Knöchel-Historie',
      'Low-Back History': 'Lendenwirbel-Historie',
      'Hip History': 'Hüft-Historie',
      'Adherence & Willingness': 'Adhärenz & Bereitschaft',
      'Mobility Willingness': 'Mobilitäts-Bereitschaft',
      'Gym Aversion': 'Abneigung gegen Kraftstudio',
      'Data Logging Willingness': 'Bereitschaft zur Datenaufzeichnung',
      'Sensor Willingness': 'Sensor-Bereitschaft',
      'Willingness to Cross-Train': 'Cross-Training-Bereitschaft',
      'Dietary & Fasting Styles': 'Ernährung & Fasten',
      'Vegetarian Diet': 'Vegetarische Ernährung',
      'Religious Fasting': 'Religiöses Fasten',
      'GI Sensitivity': 'Magen-Darm-Empfindlichkeit',
      'Metabolic & Medical': 'Stoffwechsel & Medizin',
      'Weight Trend': 'Gewichtstrend',
      'Medication context': 'Medikamentenkontext',
      'Blood Pressure context': 'Blutdruckkontext',
      'Hormonal & Gender Context': 'Hormon- & Geschlechtskontext',
      'Menstrual Cycle Tracking': 'Menstruationszyklus-Tracking',
      'Hormonal Context Notes': 'Hormonelle Hinweise',
      'Coaching Voice & Tone': 'Coaching-Ton & Stil',
      'Coaching Tone': 'Coaching-Ton',
      'Instruction Length': 'Anweisungslänge',
      'Expertise Mode': 'Expertenmodus',
      'Health vs Performance': 'Gesundheit vs. Leistung',
      'Performance Motivation': 'Leistungsmotivation',
      'Health Motivation': 'Gesundheitsmotivation',
      'Variety Need': 'Abwechslungsbedarf',
      'Race Psychology': 'Wettkampfpsychologie',
      'Reaction to Failure': 'Umgang mit Rückschlägen',
      'Training History & Goals': 'Trainingshistorie & Ziele',
      'Seasonal Goal A': 'Saisonziel A',
      'Seasonal Goal B': 'Saisonziel B',
      'Best Past Training Block': 'Bester bisheriger Trainingsblock',
      'Worst Past Training Block': 'Schwächster bisheriger Trainingsblock',
      'Home Gym Equipment': 'Heimtrainings-Ausrüstung',
      'Select workout B to compare': 'Training B zum Vergleichen wählen',
      'Workout comparison': 'Trainingsvergleich',
      'Swap A ↔ B': 'A ↔ B tauschen',
      'AVERAGE HR': 'DURCHSCHNITTS-HF',
      'Incomplete HR data': 'Unvollständige HF-Daten',
      'EFFICIENCY (EF)': 'EFFIZIENZ (EF)',
      'Requires HR on both runs': 'Erfordert HF für beide Läufe',
      'SPLITS PER KILOMETER': 'KILOMETER-SPLITS',
      'WORKOUT A': 'TRAINING A',
      'WORKOUT B': 'TRAINING B',
      'Search athletes': 'Athleten suchen',
      'Close': 'Schließen',
      'Coach': 'Coach',
      'Coach picks': 'Trainerauswahl',
      'Aerobic Base': 'Aerobe Basis',
      'Active recovery': 'Aktive Erholung',
      'Coach rebuilt the week from your availability and data.':
          'Der Coach hat die Woche aus deiner Verfügbarkeit und deinen Daten neu aufgebaut.',
      'Command Deck': 'Kommandobrücke',
      'Commitment loop reset.': 'Commitment-Loop zurückgesetzt.',
      'Complete and close': 'Abschließen und schließen',
      'Connect CGM layer': 'CGM-Layer verbinden',
      'Connections are not enough. Decision quality is the goal.':
          'Verbindungen reichen nicht. Das Ziel ist Entscheidungsqualität.',
      'Content that knows when it matters.':
          'Inhalte, die wissen, wann sie zählen.',
      'Create a mission with its own target, social pressure, and consistency rule.':
          'Erstelle eine Mission mit eigenem Ziel, sozialem Druck und Konsistenzregel.',
      'Create custom habit': 'Eigene Gewohnheit erstellen',
      'Custom habits let you turn coaching process into product: sunlight, caffeine cutoff, protein feedings, rehab work, breathwork, or any repeatable behaviour that moves outcomes.':
          'Eigene Gewohnheiten machen aus dem Coaching-Prozess ein Produkt: Sonnenlicht, Koffein-Deadline, Protein-Gaben, Reha-Arbeit, Atemübungen oder jedes wiederholbare Verhalten, das Ergebnisse bewegt.',
      'Customize': 'Anpassen',
      'Daily Tags And Notes': 'Tägliche Tags und Notizen',
      'Daily cockpit': 'Tages-Cockpit',
      'Daily context saved': 'Täglicher Kontext gespeichert',
      'Daily recovery check-in': 'Täglicher Regenerations-Check',
      'Delete': 'Löschen',
      'Details': 'Details',
      'Device Signal Command': 'Gerätesignal-Steuerung',
      'Doba opory na zemi': 'Bodenkontaktzeit',
      'Draft suggested ticket': 'Vorgeschlagenes Ticket entwerfen',
      'Drafting should feel like a return-worthy game loop, not just a tiny control buried inside athletics.':
          'Das Drafting soll sich wie eine Spielschleife anfühlen, zu der man zurückkehren will, und nicht wie ein winziges Bedienelement, das in der Leichtathletik vergraben ist.',
      'EXCHANGES TIMING': 'WECHSEL-TIMING',
      'EXERGAMING & AUDIO ADVENTURE': 'EXERGAMING & AUDIO-ABENTEUER',
      'Eat now': 'Jetzt essen',
      'Edit': 'Bearbeiten',
      'Edit card details': 'Kartendetails bearbeiten',
      'Enter your result to auto-calculate Scientific 5-Zones.':
          'Gib dein Ergebnis ein, um die wissenschaftlichen 5 Zonen automatisch zu berechnen.',
      'Estimated VDOT Score': 'Geschätzter VDOT-Wert',
      'Event Hub': 'Event-Hub',
      'Execution runway': 'Umsetzungsspielraum',
      'Export week to calendar': 'Woche in den Kalender exportieren',
      'FAN REACTION': 'FAN-REAKTION',
      'FEATURE POPULARITY (ACCESS COUNT)':
          'BELIEBTHEIT DER FUNKTIONEN (ZUGRIFFE)',
      'FINISH & ATTACH': 'ABSCHLIESSEN & ANHÄNGEN',
      'FINISH PLANE (100.000m)': 'ZIELEBENE (100.000m)',
      'Fantasy Athletics': 'Fantasy-Leichtathletik',
      'Featured lesson': 'Empfohlene Lektion',
      'First-week focus': 'Fokus der ersten Woche',
      'Fitness Cookbook': 'Fitness-Kochbuch',
      'Forecast Command': 'Prognose-Kommandozentrale',
      'Forge a challenge': 'Herausforderung schmieden',
      'Forms that turn into priority, not paperwork.':
          'Formulare, die zu Prioritäten werden, nicht zu Papierkram.',
      'Formula: Max HR = 220 - Age is just an estimate. For accurate zones, do a max HR test.':
          'Formel: max. HF = 220 - Alter ist nur eine Schätzung. Für genaue Zonen mach einen Test der maximalen Herzfrequenz.',
      'GPS Route & Elevation Tracker': 'GPS-Routen- und Höhen-Tracker',
      'Game': 'Spiel',
      'Glance first': 'Erst der Überblick',
      'Glucose Command Center': 'Glukose & Stoffwechsel',
      'Glucose checkpoint added': 'Glukose-Checkpoint hinzugefügt',
      'HEALTH SCORE': 'GESUNDHEITS-SCORE',
      'HISTORICAL PROGRESS ESTIMATES': 'HISTORISCHE FORTSCHRITTSSCHÄTZUNGEN',
      'HOTOVO': 'FERTIG',
      'Habit completion': 'Erfüllung der Gewohnheiten',
      'Habits & Check-ins Command': 'Zentrale für Gewohnheiten & Check-ins',
      'Head Coach': 'Cheftrainer',
      'Health Records Vault': 'Tresor für Gesundheitsdaten',
      'Healthy': 'Gesund',
      'High': 'Hoch',
      'Hydration': 'Hydration',
      'Hydration liters': 'Flüssigkeit in Litern',
      'INCOMING': 'EINGEHEND',
      'INJURY RISK': 'VERLETZUNGSRISIKO',
      'Import route from file': 'Route aus Datei importieren',
      'Inspect feature popularity, live latency budgets, and health scores.':
          'Sieh dir Feature-Beliebtheit, Live-Latenzbudgets und Health-Scores an.',
      'Install Health Connect': 'Health Connect installieren',
      'KOMPLET': 'BUNDLE',
      'Koupit': 'Kaufen',
      'Koupit komplet': 'Bundle kaufen',
      'L/R BALANC DOPADU': 'L/R AUFPRALLBALANCE',
      'LIVE API TRACING BUFFER (CIRCULAR LOG)':
          'LIVE-API-TRACING-PUFFER (RINGLOG)',
      'LIVE LATENCY VS PERFORMANCE BUDGETS':
          'LIVE-LATENZ VS. PERFORMANCE-BUDGETS',
      'LOCKED': 'GESPERRT',
      'Lab panel added to Health Records Vault':
          'Laborpanel zum Tresor der Gesundheitsakten hinzugefügt',
      'Launch forged challenge': 'Geschmiedete Challenge starten',
      'Launch intake': 'Aufnahme starten',
      'Lesson board': 'Lektionsübersicht',
      'Library connection': 'Verbindung zur Bibliothek',
      'Live Glassmorphic Editor': 'Live-Glassmorphic-Editor',
      'Live Race Companion': 'Live-Rennbegleiter',
      'Log Glucose Value': 'Glukosewert erfassen',
      'Low': 'Niedrig',
      'Manual glucose checkpoint added':
          'Manueller Glukose-Checkpoint hinzugefügt',
      'Mark complete': 'Als erledigt markieren',
      'Mark reviewed': 'Als geprüft markieren',
      'Meet signal board': 'Signaltafel des Wettkampfs',
      'Mud and dirt splatters from tartan shoes accumulate dynamically in real time on the athlete uniform kit and skin. Heavy splattering indicates a wet, high-effort race.':
          'Schlamm- und Schmutzspritzer von den Spikes auf der Tartanbahn sammeln sich in Echtzeit dynamisch auf Trikot und Haut des Athleten an. Starke Verschmutzung steht für ein nasses Rennen mit vollem Einsatz.',
      'NASAZENO': 'AUSGERÜSTET',
      'NOW': 'JETZT',
      'Next best moves': 'Nächste beste Schritte',
      'No POST request traces captured in circular buffer yet.':
          'Im Ringpuffer wurden noch keine POST-Request-Traces erfasst.',
      'No background sync jobs registered yet.':
          'Es sind noch keine Hintergrund-Synchronisierungsaufgaben registriert.',
      'No data': 'Keine Daten',
      'No feature access events recorded yet.':
          'Bisher wurden keine Feature-Zugriffsereignisse aufgezeichnet.',
      'Not enough quality running data yet. VO2max is now estimated mainly from your strongest usable efforts, so easy recovery runs should not drag the value down as much.':
          'Noch nicht genug hochwertige Laufdaten. VO2max wird jetzt vor allem aus deinen stärksten verwertbaren Einheiten geschätzt, sodass lockere Regenerationsläufe den Wert weniger stark nach unten ziehen sollten.',
      'Not just checkboxes. Each habit keeps a target, streak, and weekly consistency so execution is obvious at a glance.':
          'Nicht nur Häkchen. Jede Gewohnheit behält ein Ziel, eine Serie und die wöchentliche Konsistenz – so ist die Umsetzung auf einen Blick klar.',
      'Nutrition Lead': 'Ernährungsleitung',
      'OFFICIAL TV GRIT & WEAR TELEMETRY':
          'OFFIZIELLE TV-TELEMETRIE: BISS & VERSCHLEISS',
      'OFFICIAL TV PHOTO FINISH TIMING': 'OFFIZIELLE TV-ZIELFOTO-ZEITMESSUNG',
      'OUTGOING': 'AUSGEHEND',
      'Open World Athletics profile': 'World Athletics-Profil öffnen',
      'Open app settings': 'App-Einstellungen öffnen',
      'Open resource': 'Ressource öffnen',
      'Operating modes that make the next day executable.':
          'Betriebsmodi, die den nächsten Tag umsetzbar machen.',
      'PAUSE': 'PAUSE',
      'PLACE': 'PLATZ',
      'POSTGRES DATA METRICS': 'POSTGRES-DATENMETRIKEN',
      'PRO': 'PRO',
      'PUSH LIVE ACTIVITY TO OS': 'LIVE ACTIVITY AN DAS OS SENDEN',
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
      'Post-workout': 'Nach dem Training',
      'Pre-built logic for the days that usually go sideways.':
          'Vorgefertigte Logik für die Tage, die normalerweise schiefgehen.',
      'Pre-workout': 'Vor dem Training',
      'Preload the week before randomness writes it for you.':
          'Lade die Woche vor, bevor der Zufall sie für dich schreibt.',
      'Protect first': 'Zuerst schützen',
      'Protein days': 'Protein-Tage',
      'Protocol Command': 'Protokoll-Kommando',
      'Protocol activated.': 'Protokoll aktiviert.',
      'Push payload': 'Payload senden',
      'RECOMMENDED NEXT STEPS': 'EMPFOHLENE NÄCHSTE SCHRITTE',
      'RECOVERY TREND': 'REGENERATIONSTREND',
      'RESUME': 'FORTSETZEN',
      'REWARDS': 'BELOHNUNGEN',
      'RIVALS': 'RIVALEN',
      'RUNCYRA': 'RUNCYRA',
      'RUNCYRA PRO': 'RUNCYRA PRO',
      'RUNCYRA SPOTLIGHT': 'RUNCYRA SPOTLIGHT',
      'Raise an alert only when the data and context really justify it.':
          'Löse eine Warnung nur aus, wenn Daten und Kontext das wirklich rechtfertigen.',
      'Record route live with GPS': 'Route live mit GPS aufzeichnen',
      'Recovery Center': 'Regenerationszentrum',
      'Recovery Dashboard': 'Regenerations-Dashboard',
      'Recovery check-in saved.': 'Recovery-Check-in gespeichert.',
      'Refresh signal map': 'Signalkarte aktualisieren',
      'Remove': 'Entfernen',
      'Replaying API Request...': 'API-Anfrage wird erneut gesendet...',
      'Reset commitment loop': 'Commitment-Schleife zurücksetzen',
      'Resource Vault Command': 'Ressourcen-Tresor-Steuerung',
      'Result copied to clipboard — paste anywhere to share!':
          'Ergebnis in die Zwischenablage kopiert — überall einfügen und teilen!',
      'Review Inbox Command': 'Posteingang prüfen',
      'Review health records': 'Gesundheitsakte durchsehen',
      'Riegel Race Predictions': 'Riegel-Rennprognosen',
      'Route recorded successfully': 'Route erfolgreich aufgezeichnet',
      'Runcyra PLUS': 'Runcyra PLUS',
      'Runcyra PRO': 'Runcyra PRO',
      'SAVE ROUTE': 'ROUTE SPEICHERN',
      'SOIL MUD SPLATTER': 'SCHLAMMSPRITZER',
      'START': 'START',
      'START GPS TRACKING': 'GPS-TRACKING STARTEN',
      'SYNC RUN RESILIENCY RATIO': 'LAUF-RESILIENZ-RATIO SYNCHRONISIEREN',
      'Save': 'Speichern',
      'Save changes': 'Änderungen speichern',
      'Save habit': 'Gewohnheit speichern',
      'Save surface preset': 'Oberflächen-Preset speichern',
      'Scenario Planner': 'Szenario-Planer',
      'Section': 'Abschnitt',
      'Send to calendar': 'An Kalender senden',
      'Set the direction once so the app can feel like a daily athlete system instead of a generic dashboard.':
          'Lege die Richtung einmal fest, damit sich die App wie ein tägliches Athletensystem anfühlt und nicht wie ein generisches Dashboard.',
      'Share': 'Teilen',
      'Share athlete card': 'Athletenkarte teilen',
      'Share customized PNG': 'Angepasstes PNG teilen',
      'Simulate DB Outage (Degraded Mode)':
          'DB-Ausfall simulieren (eingeschränkter Modus)',
      'Sleep Command Center': 'Schlaf & Erholung',
      'Sleep & Circadian Rhythm': 'Schlaf & Zirkadianer Rhythmus',
      'Sleep Architecture': 'Schlafarchitektur',
      'Biomarkers & Lab Records': 'Biomarker & Laborberichte',
      'Health Records': 'Gesundheitsdaten',
      'Starter Lab Panels': 'Starter-Laborprofile',
      'Priority Biomarkers': 'Prioritäts-Biomarker',
      'Circadian Wake Anchor': 'Zirkadianer Weck-Anker',
      'Sleep Metrics': 'Schlafmetriken',
      'Sleep Schedule': 'Schlafplan',
      'Recovery Insights': 'Erholungs-Erkenntnisse',
      'Smart Wake Flexibility': 'Flexibilität des Smart-Weckens',
      'Sponsor contract has ended — find a new deal!':
          'Sponsorenvertrag ist ausgelaufen — finde einen neuen Deal!',
      'Stable': 'Stabil',
      'Start My Athlete System': 'Mein Athleten-System starten',
      'Story Export': 'Story-Export',
      'Streak': 'Serie',
      'Submit to review inbox': 'An den Prüf-Posteingang senden',
      'Support signals': 'Unterstützende Signale',
      'Surface payload bridge': 'Payload-Bridge anzeigen',
      'Surfaces that show the right thing first.':
          'Oberflächen, die zuerst das Richtige zeigen.',
      'Swipe through the workouts the coach thinks matter most right now.':
          'Wisch dich durch die Workouts, die der Coach gerade für am wichtigsten hält.',
      'Synchronizace Live Activity s OS...':
          'Live Activity wird mit dem OS synchronisiert...',
      'TEAM RECORD': 'TEAMREKORD',
      'TOTAL TIME': 'GESAMTZEIT',
      'TYP DOPADU (VOLBA PRO SIMULACI):':
          'AUFPRALLTYP (AUSWAHL FÜR DIE SIMULATION):',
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
      'This command layer is intentionally short-form: the resource should be something you can actually use today, not something that lives in backlog guilt.':
          'Diese Kommandoebene ist bewusst kurz gehalten: Die Ressource soll etwas sein, das du heute wirklich nutzen kannst, und nicht etwas, das nur mit schlechtem Gewissen im Backlog liegt.',
      'This hub is stronger than a normal badge page because it shows active runway, momentum, and the next unlock path across training, nutrition, and habits at the same time.':
          'Dieser Hub ist stärker als eine normale Abzeichen-Seite, weil er gleichzeitig aktive Reserve, Momentum und den nächsten Freischaltpfad über Training, Ernährung und Gewohnheiten hinweg zeigt.',
      'This layer makes your app feel coached without paying for AI: daily control, weekly consistency, recovery friction, and behavioural follow-through in one place.':
          'Diese Ebene gibt deiner App das Gefühl von Coaching, ohne für AI zu zahlen: tägliche Kontrolle, wöchentliche Konsistenz, Regenerations-Reibung und Verhaltens-Follow-through an einem Ort.',
      'This screen turns raw health-store samples into recovery context, hidden load, and trend structure instead of isolated numbers.':
          'Dieser Bildschirm verwandelt rohe Health-Store-Samples in Erholungskontext, versteckte Last und Trendstruktur statt isolierter Zahlen.',
      'Time': 'Zeit',
      'Timeline': 'Zeitleiste',
      'Today': 'Heute',
      'Toggles client-side and server-side fallback resilience mechanisms.':
          'Schaltet clientseitige und serverseitige Fallback-Resilienzmechanismen um.',
      'Tracked meet lanes': 'Erfasste Wettkampfbahnen',
      'Training rhythm': 'Trainingsrhythmus',
      'UNUSED FEATURES (PRUNING OPPORTUNITIES)':
          'UNGENUTZTE FUNKTIONEN (KÜRZUNGSPOTENZIAL)',
      'Unfollow': 'Nicht mehr folgen',
      'Use this as a runway, not a second brain. The goal is to reduce friction before the race, not create more browsing.':
          'Nutze das als Startbahn, nicht als zweites Gehirn. Ziel ist weniger Reibung vor dem Wettkampf, nicht mehr Herumklicken.',
      'VE SLOTU': 'IM SLOT',
      'SPUSTIT ŠTAFETU': 'STAFFEL STARTEN',
      'SPUSTIT VÍCEBOJ': 'MEHRKAMPF STARTEN',
      'Aktivní': 'Aktiv',
      'Neaktivní': 'Inaktiv',
      'Kapitán': 'Kapitän',
      'Sprinter': 'Sprinter',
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
      'View details': 'Details anzeigen',
      'WEEKLY BIOMETRICAL AURA CREATOR (WRAPPED)':
          'WÖCHENTLICHER BIOMETRISCHER AURA-CREATOR (WRAPPED)',
      'WELCOME BACK': 'WILLKOMMEN ZURÜCK',
      'WORLD RECORD': 'WELTREKORD',
      'Waiting for live HTTP requests to populate latency metrics...':
          'Warte auf Live-HTTP-Anfragen, um die Latenzmetriken zu füllen...',
      'Wake Anchor Time': 'Anker-Aufwachzeit',
      'Wake first': 'Zuerst aufwachen',
      'Watch': 'Beobachten',
      'Weekly Autopilot': 'Wöchentlicher Autopilot',
      'Weekly OS': 'Wochen-OS',
      'Welcome to RUNCYRA': 'Willkommen bei RUNCYRA',
      'What happens next': 'Was als Nächstes passiert',
      'Whole recipe': 'Ganzes Rezept',
      'Why the center says this': 'Warum das Center das sagt',
      'Why this profile matters': 'Warum dieses Profil wichtig ist',
      'Widget Studio': 'Widget-Studio',
      'Your adaptive dashboard': 'Dein adaptives Dashboard',
      'Zone': 'Zone',
      'days': 'Tage',
      'min/km': 'min/km',
      'The Wake Anchor acts as a circadian rhythm stabilizer. By setting a fixed wake-up anchor, you align your body\'s biological clock, which stabilizes melatonin release, makes sleep onset easier, and increases sleep efficiency.':
          'Der Wake Anchor stabilisiert den zirkadianen Rhythmus. Eine feste Aufstehzeit richtet deine innere Uhr aus, stabilisiert die Melatoninausschüttung, erleichtert das Einschlafen und erhöht die Schlafeffizienz.',
      'You have the right to:\n\n• Access your personal data\n• Correct inaccurate data\n• Delete your account and data\n• Export your data in a portable format\n• Opt out of certain data collection\n\nTo exercise these rights, please contact us through the app.':
          'Du hast das Recht:\n\n• Auf deine personenbezogenen Daten zuzugreifen\n• Unrichtige Daten zu berichtigen\n• Dein Konto und deine Daten zu löschen\n• Deine Daten in einem portablen Format zu exportieren\n• Bestimmter Datenerhebung zu widersprechen\n\nWende dich zur Ausübung dieser Rechte über die App an uns.',
      'Your data is stored securely using industry-standard encryption. We use AWS Serverless as our backend service provider, which maintains appropriate security certifications and protocols.\n\nYou can export or delete your data at any time through the app settings.':
          'Deine Daten werden sicher und mit branchenüblicher Verschlüsselung gespeichert. Als Backend-Anbieter nutzen wir AWS Serverless, das über entsprechende Sicherheitszertifizierungen und -verfahren verfügt.\n\nDu kannst deine Daten jederzeit in den App-Einstellungen exportieren oder löschen.',
      'Here\'s what happened': 'Das ist passiert',
      'This section hit a snag.\nTry again in a moment.':
          'Dieser Abschnitt hat gehakt.\nVersuch es gleich noch einmal.',
      'To use certain features of the App, you may need to create an account. You are responsible for:\n\n• Maintaining the confidentiality of your login credentials\n• All activities that occur under your account\n• Notifying us immediately of any unauthorized use\n\nWe reserve the right to suspend or terminate accounts that violate these terms.':
          'Für bestimmte Funktionen der App musst du eventuell ein Konto anlegen. Du bist verantwortlich für:\n\n• Die Vertraulichkeit deiner Zugangsdaten\n• Alle Aktivitäten unter deinem Konto\n• Die sofortige Meldung unbefugter Nutzung\n\nWir behalten uns vor, Konten zu sperren oder zu kündigen, die gegen diese Bedingungen verstoßen.',
      'Open the lab and health vault so recovery decisions can lean on longer-horizon biological context, not only today\'s live device signals.':
          'Öffne Labor und Gesundheitstresor, damit sich Regenerationsentscheidungen auf längerfristigen biologischen Kontext stützen und nicht nur auf die heutigen Live-Signale der Geräte.',
      'Today\'s operating habits': 'Heutige Arbeitsgewohnheiten',
      'Save today\'s check-in': 'Heutigen Check-in speichern',
      'We collect information you provide directly to us, such as:\n\n• Account information (name, email, profile picture)\n• Training data (activities, routes, heart rate, pace, elevation)\n• Equipment information (shoes, bikes)\n• Personal records and achievements\n\nWe also collect data from connected services like Strava, including your activities and performance metrics.':
          'Wir erheben Daten, die du uns direkt gibst, zum Beispiel:\n\n• Kontodaten (Name, E-Mail, Profilbild)\n• Trainingsdaten (Aktivitäten, Routen, Herzfrequenz, Pace, Höhenmeter)\n• Ausrüstungsdaten (Schuhe, Räder)\n• Persönliche Bestleistungen und Erfolge\n\nAußerdem erheben wir Daten aus verbundenen Diensten wie Strava, einschließlich deiner Aktivitäten und Leistungswerte.',
      'We use the information we collect to:\n\n• Provide, maintain, and improve our services\n• Track your training progress and performance\n• Calculate training zones, streaks, and achievements\n• Sync data with connected third-party services\n• Send you notifications about your training\n• Ensure data accuracy and security':
          'Wir verwenden die erhobenen Daten, um:\n\n• Unsere Dienste bereitzustellen, zu betreiben und zu verbessern\n• Deinen Trainingsfortschritt und deine Leistung zu verfolgen\n• Trainingszonen, Serien und Erfolge zu berechnen\n• Daten mit verbundenen Drittdiensten zu synchronisieren\n• Dir Benachrichtigungen zum Training zu senden\n• Datengenauigkeit und Sicherheit zu gewährleisten',
      'The App provides fitness tracking and analytics tools. While we strive to ensure data accuracy, we cannot guarantee the precision of all measurements (heart rate, pace, distance, elevation, etc.). Use the data as a reference tool, not as medical or professional advice.\n\nConsult with qualified professionals for training programs, health assessments, or any medical concerns.':
          'Die App bietet Werkzeuge zum Fitness-Tracking und zur Analyse. Wir bemühen uns um genaue Daten, können die Präzision aller Messungen (Herzfrequenz, Pace, Distanz, Höhenmeter usw.) aber nicht garantieren. Nutze die Daten als Orientierung, nicht als medizinischen oder fachlichen Rat.\n\nWende dich bei Trainingsplänen, Gesundheitsuntersuchungen oder gesundheitlichen Beschwerden an qualifizierte Fachleute.',
      'You agree to use the App only for lawful purposes and in accordance with these Terms. You shall not:\n\n• Use the App in any way that violates applicable laws\n• Attempt to gain unauthorized access to any systems\n• Interfere with or disrupt the App or servers\n• Transmit any harmful code or malicious content\n• Impersonate any person or entity':
          'Du verpflichtest dich, die App nur für rechtmäßige Zwecke und im Einklang mit diesen Bedingungen zu nutzen. Du darfst nicht:\n\n• Die App auf eine Weise nutzen, die geltendes Recht verletzt\n• Unbefugten Zugriff auf Systeme versuchen\n• Die App oder Server stören oder beeinträchtigen\n• Schädlichen Code oder bösartige Inhalte übertragen\n• Dich als eine andere Person oder Stelle ausgeben',
      'Apply & Replan': 'Übernehmen & neu planen',
      'Calculate': 'Berechnen',
      'Coaching Profile & Context': 'Coaching-Profil & Kontext',
      'Coaching Profile updated & synced. Plan is recalculating!':
          'Coaching-Profil aktualisiert und synchronisiert. Der Plan wird neu berechnet!',
      'Edit Pace Zones': 'Pace-Zonen bearbeiten',
      'FINISHED': 'ABGESCHLOSSEN',
      'Max (slower)': 'Max (langsamer)',
      'Min (faster)': 'Min (schneller)',
      'No matching actions or screens found.':
          'Keine passenden Aktionen oder Screens gefunden.',
      'Pinned screen to top': 'Screen oben angeheftet',
      'Recent activity data is loading...':
          'Aktuelle Aktivitätsdaten werden geladen...',
      'Search...': 'Suchen...',
      'System Health & Diagnostics': 'Systemzustand & Diagnose',
      'Training zones': 'Trainingszonen',
      'Unpinned screen': 'Screen gelöst',
      // Interpolated templates: trWith / trPlural placeholders, not
      // Dart interpolation — see TranslatableString.trWith.
      'Add to {meal}': 'Hinzufügen zu: {meal}',
      'Add {discipline} Record': '{discipline}-Rekord hinzufügen',
      'Combo: x{count}': 'Combo: x{count}',
      'Contains {discipline}': 'Enthält {discipline}',
      'Creator export failed: {error}':
          'Creator-Export fehlgeschlagen: {error}',
      'Current: {phase}': 'Aktuell: {phase}',
      'Decision for {date}. The coach is combining training data with your readiness check-in.':
          'Entscheidung für {date}. Der Coach kombiniert Trainingsdaten mit deinem Readiness-Check-in.',
      'Delete "{performance}" from {discipline}?':
          '„{performance}“ aus {discipline} löschen?',
      'Edit {discipline} Record': 'Rekord bearbeiten: {discipline}',
      'Edit {food}': '{food} bearbeiten',
      'Google sign-in failed: {error}':
          'Google-Anmeldung fehlgeschlagen: {error}',
      'Import failed: {error}': 'Import fehlgeschlagen: {error}',
      'Imported {n} activity|Imported {n} activities|Imported {n} activities':
          '{n} Aktivität importiert|{n} Aktivitäten importiert|{n} Aktivitäten importiert',
      'Last sync error: {error}':
          'Fehler bei der letzten Synchronisierung: {error}',
      'Low {low}%  •  Moderate {moderate}%  •  High {high}%':
          'Niedrig {low}%  •  Mittel {moderate}%  •  Hoch {high}%',
      'Most neglected right now: {discipline}.':
          'Momentan am meisten vernachlässigt: {discipline}.',
      'New {imported} • Replaced {replaced} • Upgraded {upgraded} • Removed {removed}':
          'Neu {imported} • Ersetzt {replaced} • Aktualisiert {upgraded} • Entfernt {removed}',
      'Nutrients per {amount}{unit}': 'Nährstoffe pro {amount}{unit}',
      'Open conquest map • {reset}': 'Eroberungskarte öffnen • {reset}',
      'Quick add as {category} even if the exact database item is missing.':
          'Schnell als {category} hinzufügen, auch wenn der genaue Datenbankeintrag fehlt.',
      'Scanned item looks like {scanned}, but you are in {category}.':
          'Der gescannte Artikel sieht nach {scanned} aus, aber du bist in {category}.',
      'Show only matches for: {discipline}':
          'Nur Wettkämpfe anzeigen für: {discipline}',
      'Story export failed: {error}': 'Story-Export fehlgeschlagen: {error}',
      'Success: {definition}': 'Erfolg: {definition}',
      'Sync done: {imported} new, {replaced} replaced, {upgraded} upgraded, {skipped} skipped, {duplicates} duplicates removed.':
          'Synchronisierung fertig: {imported} neu, {replaced} ersetzt, {upgraded} aktualisiert, {skipped} übersprungen, {duplicates} Duplikate entfernt.',
      'Sync failed: {error}': 'Synchronisierung fehlgeschlagen: {error}',
      'TOP RESULTS: {discipline}': 'TOP-ERGEBNISSE: {discipline}',
      'This estimate watches the activities you already have and every new one you add, but it currently needs steady running sessions with distance and time to calculate a reliable VO2max trend. Filtered activities in view: {count}.':
          'Diese Schätzung berücksichtigt deine vorhandenen Aktivitäten und jede neue, die du hinzufügst, benötigt aber gleichmäßige Laufeinheiten mit Distanz und Zeit, um einen verlässlichen VO2max-Trend zu berechnen. Gefilterte Aktivitäten in der Ansicht: {count}.',
      'Trap: {trap}': 'Falle: {trap}',
      'Travel days before race: {days}': 'Reisetage vor dem Wettkampf: {days}',
      '{athlete} already has enough live proof to turn progress into social output.':
          '{athlete} hat bereits genug Live-Nachweise, um Fortschritt in Social-Content zu verwandeln.',
      '{athlete} is one of the live names shaping the {discipline} story right now. This is exactly the kind of athletics signal worth tracking and sharing.':
          '{athlete} ist einer der aktuellen Namen, die gerade die Geschichte von {discipline} prägen. Genau solche Leichtathletik-Signale lohnt es sich zu verfolgen und zu teilen.',
      '{athlete} owns the current spotlight lead with {mark} from {venue}. Reopening this board should feel like checking a live athletics cover, not a static table.':
          '{athlete} führt derzeit mit {mark} ({venue}). Diese Übersicht soll sich wie ein lebendiges Leichtathletik-Cover anfühlen, nicht wie eine statische Tabelle.',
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
      '{n} tracked athlete|{n} tracked athletes|{n} tracked athletes':
          '{n} verfolgter Athlet|{n} verfolgte Athleten|{n} verfolgte Athleten',
      '{title} • {current}/{target} • {participants} athletes':
          '{title} • {current}/{target} • {participants} Athleten',
      '{venue} • {surface} • travel {days} d':
          '{venue} • {surface} • Anreise {days} d',
      '{zone} held {percentage}% of the session.':
          '{zone} machte {percentage}% der Einheit aus.',
      'A deeper read of your last {n} day.|A deeper read of your last {n} days.|A deeper read of your last {n} days.':
          'Ein tieferer Blick auf deinen letzten {n} Tag.|Ein tieferer Blick auf deine letzten {n} Tage.|Ein tieferer Blick auf deine letzten {n} Tage.',
      'Add your own context for {day}.{month}.{year} so score changes make more sense later.':
          'Füge deinen eigenen Kontext für den {day}.{month}.{year} hinzu, damit Score-Änderungen später mehr Sinn ergeben.',
      'COLLECTION {name}': 'KOLLEKTION {name}',
      'Exchange {leg} / {total}': 'Wechsel {leg} / {total}',
      'GPS Route Attached: {distance} km, +{elevation} m elevation gain!':
          'GPS-Route angehängt: {distance} km, +{elevation} m Höhengewinn!',
      'GPS Route Attached: {distance} mi, +{elevation} ft elevation gain!':
          'GPS-Route angehängt: {distance} mi, +{elevation} ft Höhengewinn!',
      'Latest {latest} • best window {window}':
          'Zuletzt {latest} • bester Bereich {window}',
      'Official timing cross-validation verified place {place} at exactly {time} seconds.':
          'Die offizielle Zeitmessung bestätigte Platz {place} bei exakt {time} Sekunden.',
      'Still missing: {signals}': 'Fehlt noch: {signals}',
      'Target count: {count}': 'Zielanzahl: {count}',
      'VIRAL MOMENT: {reason}': 'VIRALER MOMENT: {reason}',
      'Vulnerability: {risk}%': 'Verletzlichkeit: {risk}%',
      '{challenge} claimed! +{xp} XP  +{coins}🪙':
          '{challenge} eingelöst! +{xp} XP  +{coins}🪙',
      '{minutes} min • {kcal} kcal • {protein} g protein':
          '{minutes} min • {kcal} kcal • {protein} g Protein',
      '{n} export|{n} exports|{n} exports':
          '{n} Export|{n} Exporte|{n} Exporte',
      '{n} min|{n} mins|{n} mins': '{n} Min.|{n} Min.|{n} Min.',
      '{n} recent session is currently feeding this academy state.|{n} recent sessions are currently feeding this academy state.|{n} recent sessions are currently feeding this academy state.':
          '{n} aktuelle Einheit fließt derzeit in diesen Akademie-Status ein.|{n} aktuelle Einheiten fließen derzeit in diesen Akademie-Status ein.|{n} aktuelle Einheiten fließen derzeit in diesen Akademie-Status ein.',
      '{percent}% to goal': '{percent}% zum Ziel',
      '{ranks} · {slots} ve slotech': '{ranks} · {slots} in Slots',
      '{state} recovery state': 'Regenerationsstatus: {state}',
      '{tier} tier · Based on your best personal record ({distance}m in {time})':
          'Stufe {tier} · basiert auf deinem besten persönlichen Rekord ({distance} m in {time})',
      '{unlocked} OF {total} UNLOCKED': '{unlocked} VON {total} FREIGESCHALTET',
      'Level {from} to level {to}': 'Von Level {from} auf Level {to}',
      'Lane {lane}': 'Bahn {lane}',
      'Prestige {prestige}': 'Prestige {prestige}',
      'Gap: {gap}': 'Lücke: {gap}',
      'Server Time: {time}': 'Serverzeit: {time}',
      'Week {week}': 'Woche {week}',
      '{source} • {count} biomarkers': '{source} • {count} Biomarker',
      '{count} IN BUFFER': '{count} IM PUFFER',
      '{n} Kudos|{n} Kudos|{n} Kudos': '{n} Kudos|{n} Kudos|{n} Kudos',
      '{count} quality runs contributed to this estimate in {range}. The model now leans on your best recent valid efforts, so rebuilding fitness after a break should look more like a controlled rise instead of being flattened by easy days.':
          'Zu dieser Schätzung haben {count} hochwertige Läufe beigetragen ({range}). Das Modell stützt sich jetzt auf deine besten jüngsten gültigen Leistungen, sodass der Formaufbau nach einer Pause eher wie ein kontrollierter Anstieg aussieht, statt von lockeren Tagen gedrückt zu werden.',
      'Why now: {reason}': 'Warum jetzt: {reason}',
      'Week {week} · {round} · {event}': 'Woche {week} · {round} · {event}',
      'Load: {load}%': 'Last: {load}%',
      'Time: {time}': 'Zeit: {time}',
      '{n} Comment|{n} Comments|{n} Comments':
          '{n} Kommentar|{n} Kommentare|{n} Kommentare',
      'Export failed: {error}': 'Export fehlgeschlagen: {error}',
      'Athlete card export failed: {error}':
          'Export der Athletenkarte fehlgeschlagen: {error}',
      'COACH — {phase}': 'COACH — {phase}',
      'Error saving configuration: {error}':
          'Fehler beim Speichern der Konfiguration: {error}',
      'Time Saved: -{seconds}s': 'Zeitersparnis: -{seconds}s',
      '{delta} fans': '{delta} Fans',
      'Recommended: {type}': 'Empfohlen: {type}',
      'Exchange {number}': 'Wechsel {number}',
      'Wind {wind}': 'Wind {wind}',
      'Energy: {energy}%': 'Energie: {energy}%',
      '{n} call|{n} calls|{n} calls': '{n} Aufruf|{n} Aufrufe|{n} Aufrufe',
      '{n} pt|{n} pts|{n} pts': '{n} Pkt.|{n} Pkt.|{n} Pkt.',
      'Unlocked {date}': 'Freigeschaltet {date}',
      'Next unlock: {title}': 'Nächste Freischaltung: {title}',
      '{event} · Week {week}': '{event} · Woche {week}',
      'SEASON {season}': 'SAISON {season}',
      '{window} · {count} participants': '{window} · {count} Teilnehmer',
      'Flow {level}/4': 'Stärke {level}/4',
      'Failed to set degradation simulation: {error}':
          'Festlegen der Degradationssimulation fehlgeschlagen: {error}',
      '{n} module|{n} modules|{n} modules': '{n} Modul|{n} Module|{n} Module',
      'START SEASON {season}': 'SAISON {season} STARTEN',
      'Use "{query}"': '"{query}" verwenden',
      'Target: {value}': 'Ziel: {value}',
      'Cycle log updated: {symptom}': 'Zyklusprotokoll aktualisiert: {symptom}',
      'REPLAY RESULT: {code}': 'REPLAY-ERGEBNIS: {code}',
      'SEASON {season} CALENDAR': 'KALENDER SAISON {season}',
      'Injury: {status} — performance penalty applies':
          'Verletzung: {status} — Leistungsabzug wird angewendet',
      'Participants: {count}': 'Teilnehmer: {count}',
      'Replay failed: {error}': 'Erneutes Senden fehlgeschlagen: {error}',
      'fresh venue': 'frischer Austragungsort',
      'latest mark': 'neueste Leistung',
      'hot country': 'gefragtes Land',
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
      'Close tactics': 'Taktik schließen',
      'Easy Recovery': 'Leichte Regeneration',
      'Active days': 'Aktive Tage',
      'Select activities': 'Aktivitäten auswählen',
      'Import {n} activities': '{n} Aktivitäten importieren',
      'Voice Input': 'Spracheingabe',
      'Processing...': 'Wird verarbeitet...',
      'Write a message...': 'Nachricht schreiben...',
      'Total Distance': 'Gesamtdistanz',
      'Open streaks': 'Serien öffnen',
      'Weekly guardrails': 'Wöchentliche Leitplanken',
      'Open overlay studio': 'Overlay-Studio öffnen',
      'Sharing...': 'Wird geteilt...',
      'Generate a clean shareable story card from this activity in seconds.':
          'Erstelle in Sekundenschnelle eine saubere, teilbare Story-Karte aus dieser Aktivität.',
      'Ideal for a PB run, race result, long run, or clean comeback post.':
          'Ideal für eine Bestzeit, ein Rennergebnis, einen langen Lauf oder einen Comeback-Post.',
      'None': 'Keine',
      'Unmatched gear ID': 'Nicht zugeordnete Ausrüstungs-ID',
      'Select gear': 'Ausrüstung wählen',
      'Gear updated': 'Ausrüstung aktualisiert',
      'Session timeout': 'Sitzungs-Timeout',
      'Auto-lock timeout after inactivity':
          'Automatische Sperre nach Inaktivität',
      'Session expiring soon': 'Sitzung läuft bald ab',
      'Your session will lock soon due to inactivity.':
          'Ihre Sitzung wird wegen Inaktivität bald gesperrt.',
      'Extend session': 'Sitzung verlängern',
      'Disable timeout': 'Timeout deaktivieren',
      'Undo': 'Rückgängig',
      'Delete meal?': 'Mahlzeit löschen?',
      'Delete race event?': 'Wettkampf löschen?',
      'Reset commitment loop?': 'Verpflichtungsschleife zurücksetzen?',
      'Remove follower?': 'Follower entfernen?',
      'Disconnect CGM?': 'CGM trennen?',
      'Clear active protocol?': 'Aktives Protokoll löschen?',
      'Delete privacy zone?': 'Datenschutzzone löschen?',
      'Remove hydration entry?': 'Trinkeintrag entfernen?',
      'Exercise removed': 'Übung entfernt',
      'Day removed': 'Tag entfernt',
      'Route removed': 'Route entfernt',
      'Delete preset?': 'Vorlage löschen?',
      'Voice Coach Volume': 'Lautstärke des Sprachcoaches',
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
      'Olympic Starter Pack ⚡️': 'Olympia-Starter-Paket ⚡️',
      'Exclusive bundle for a rocket start and streak protection.':
          'Exklusives Paket für einen Raketenstart und Serien-Schutz.',
      'Diamonds': 'Diamanten',
      'Energy EC': 'Energie EC',
      'Streak Shield': 'Streak-Schild',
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
      'Send support email to {email}': 'Support-E-Mail an {email} senden',
      'Fan': 'Fan',
      'Live Beacon is unavailable in offline mode.':
          'Live Beacon ist im Offline-Modus nicht verfügbar.',
      'Track my live workout ({athlete}) on RunCyra Live Beacon: {url}':
          'Verfolge mein Live-Training ({athlete}) auf RunCyra Live Beacon: {url}',
      'Give me a tough challenge!': 'Gib mir eine harte Herausforderung!',
      'How do I push through fatigue?': 'Wie überwinde ich Müdigkeit?',
      'Why run block starts?': 'Warum Blockstarts trainieren?',
      'How should I breathe today?': 'Wie sollte ich heute atmen?',
      'How to calm my mind before a race?':
          'Wie beruhige ich meinen Kopf vor dem Rennen?',
      'What to do for calf tightness?': 'Was tun bei Wadenverhärtung?',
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
      'Signing out clears local data from this device after syncing your profile, plans, and settings. Device-only encrypted records (raw GPS routes, health/clinical logs, workouts, and nutrition logs) are not uploaded to cloud backup and will be removed.':
          'Beim Abmelden werden lokale Daten nach der Synchronisierung von Profil, Plänen und Einstellungen gelöscht. Nur lokal verschlüsselte Daten (GPS-Rohrouten, Gesundheitsdaten, Trainings und Ernährung) werden nicht in die Cloud gesichert und entfernt.',
      'Cloud backup incomplete': 'Cloud-Backup unvollständig',
      'Cloud sync could not finish (Offline Mode or unavailable connection). Signing out now will permanently erase unsynced local data on this device.':
          'Die Cloud-Synchronisierung konnte nicht abgeschlossen werden (Offline-Modus oder keine Verbindung). Wenn du dich jetzt abmeldest, gehen nicht gesicherte lokale Daten dauerhaft verloren.',
      'Sign out & erase local data': 'Abmelden & lokale Daten löschen',
      'Delete account & data?': 'Konto & Daten löschen?',
      'This action is irreversible. All your data, activities, training plans, and settings will be permanently deleted.':
          'Diese Aktion ist endgültig. Alle deine Daten, Aktivitäten, Trainingspläne und Einstellungen werden dauerhaft gelöscht.',
      'DELETE EVERYTHING': 'ALLES LÖSCHEN',
      'Confirm your identity to permanently delete your account':
          'Bestätige deine Identität, um das Konto dauerhaft zu löschen',
      'unknown error': 'unbekannter Fehler',
      'Cloud data deletion failed': 'Löschen der Cloud-Daten fehlgeschlagen',
      'Could not permanently delete remote data ({reason}). Local data was kept so you do not lose access without complete removal. Check your connection and try again.':
          'Remote-Daten konnten nicht dauerhaft gelöscht werden ({reason}). Lokale Daten wurden behalten, damit du keinen Zugriff verlierst. Prüfe deine Verbindung und versuche es erneut.',
      'Your account and data have been permanently deleted.':
          'Dein Konto und deine Daten wurden dauerhaft gelöscht.',
      'Deletion error: {error}': 'Fehler beim Löschen: {error}',
      'Could not read the selected file.':
          'Die ausgewählte Datei konnte nicht gelesen werden.',
      'Restore data from backup?': 'Daten aus Backup wiederherstellen?',
      'Profile: {name}': 'Profil: {name}',
      'Workouts: {count}': 'Trainings: {count}',
      'Equipment (shoes): {count}': 'Ausrüstung (Schuhe): {count}',
      'Nutrition & goals: {count}': 'Ernährung & Ziele: {count}',
      'GDPR consents: {count}': 'DSGVO-Einwilligungen: {count}',
      'Existing data will be kept — only missing records will be added.':
          'Vorhandene Daten bleiben erhalten — nur fehlende Einträge werden ergänzt.',
      ' (skipped duplicates: {count})': ' (Duplikate übersprungen: {count})',
      'Restored: {sessions} workouts, {equipment} equipment, {nutrition} nutrition{duplicates}':
          'Wiederhergestellt: {sessions} Trainings, {equipment} Ausrüstung, {nutrition} Ernährung{duplicates}',
      'Confirm your identity to export sensitive data':
          'Bestätige deine Identität für den Export sensibler Daten',
      'Export of personal data under GDPR Article 20 (Right to data portability).':
          'Export personenbezogener Daten gemäß Art. 20 DSGVO (Datenübertragbarkeit).',
      'Data export error: {error}': 'Fehler beim Datenexport: {error}',
      'Privacy & Data': 'Datenschutz & Daten',
      'Data processing consent': 'Einwilligung zur Datenverarbeitung',
      'Activity tracking': 'Aktivitäts-Tracking',
      'GPS routes, distance, pace — required for core app features':
          'GPS-Routen, Distanz, Pace — für Kernfunktionen erforderlich',
      'Health metrics': 'Gesundheitsmetriken',
      'Heart rate, HRV, sleep and steps from Apple Health':
          'Herzfrequenz, HRV, Schlaf und Schritte aus Apple Health',
      'Heart rate, HRV, sleep and steps from Health Connect':
          'Herzfrequenz, HRV, Schlaf und Schritte aus Health Connect',
      'Meals, barcode scans, daily intake':
          'Mahlzeiten, Barcode-Scans, Tagesbedarf',
      'Sensitive health data': 'Sensible Gesundheitsdaten',
      'Body weight, menstrual cycle, biomarkers':
          'Körpergewicht, Zyklus, Biomarker',
      'AI personalization': 'KI-Personalisierung',
      'Behavioral data for AI training coach':
          'Verhaltensdaten für den KI-Laufcoach',
      'Analytics': 'Analyse',
      'Anonymous feature usage data (no PII)':
          'Anonyme Nutzungsdaten (keine PII)',
      'GDPR Rights': 'DSGVO-Rechte',
      'Export my data': 'Meine Daten exportieren',
      'Download a JSON file with your activities, nutrition, goals, and profile (Art. 20)':
          'JSON-Datei mit Aktivitäten, Ernährung, Zielen und Profil herunterladen (Art. 20)',
      'Restoring backup...': 'Backup wird wiederhergestellt...',
      'Restore data from backup': 'Daten aus Backup wiederherstellen',
      'Upload a JSON backup to restore missing workouts, goals, and gear':
          'JSON-Backup hochladen, um fehlende Trainings, Ziele und Ausrüstung zu ergänzen',
      'Delete account & all data': 'Konto und alle Daten löschen',
      'Irreversible — immediately deletes everything (GDPR Art. 17)':
          'Unwiderruflich — löscht alles sofort (Art. 17 DSGVO)',
      'You have been signed out.': 'Du wurdest erfolgreich abgemeldet.',
      'Cloud sync completed successfully.':
          'Cloud-Synchronisierung erfolgreich abgeschlossen.',
      'Backup skipped: {reason}': 'Backup übersprungen: {reason}',
      'no changes': 'keine Änderungen',
      'Restore data from cloud?': 'Daten aus der Cloud wiederherstellen?',
      'Downloads your synced profile, training plans, and settings from cloud backup. Device-only encrypted workouts, GPS routes, and health/nutrition logs are not included.':
          'Lädt dein synchronisiertes Profil, Trainingspläne und Einstellungen aus dem Cloud-Backup. Nur lokal verschlüsselte Trainings, GPS-Routen sowie Gesundheits- und Ernährungsdaten sind nicht enthalten.',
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
      'Google account': 'Google-Konto',
      'Backup error': 'Backup-Fehler',
      'Sync pending': 'Sync ausstehend',
      'Backup active': 'Backup aktiv',
      'Cloud unavailable': 'Cloud nicht verfügbar',
      '[Vacation: -30% volume]': '[Urlaub: -30 % Umfang]',
      '[Taper: pre-race freshness]': '[Taper: Frische vor dem Wettkampf]',
      'Rest': 'Ruhe',
      '+60 g complex carbs before training.':
          '+60 g komplexe Kohlenhydrate vor dem Training.',
      'Heavy legs from strength training ({pct}%)':
          'Schwere Beine vom Krafttraining ({pct} %)',
      "Swap today's {workout} for a 35–45 min easy Z2 jog and move quality to tomorrow.":
          'Tausche heute {workout} gegen 35–45 Min. lockeres Z2-Joggen und verschiebe die Qualität auf morgen.',
      'Prioritize 2.1 g/kg protein and magnesium for recovery.':
          'Priorisiere 2,1 g/kg Protein und Magnesium für die Regeneration.',
      'Low morning readiness ({score}%)':
          'Niedrige Morgen-Readiness ({score} %)',
      "HRV and sleep indicate fatigue — lower today's intensity to easy Z2.":
          'HRV und Schlaf zeigen Ermüdung — senke die heutige Intensität auf lockeres Z2.',
      'Focus on electrolyte hydration and an early bedtime.':
          'Konzentriere dich auf Elektrolyt-Hydration und frühen Schlaf.',
      'Green wave ({score}% readiness)': 'Grüne Welle ({score} % Readiness)',
      'Legs are fresh and recovery is peak — ideal day for target paces or a PR.':
          'Die Beine sind frisch und die Erholung top — idealer Tag für Zieltempo oder Bestzeit.',
      'Top up fast carbs 60–90 min before your session.':
          'Nimm 60–90 Min. vor der Einheit schnelle Kohlenhydrate zu dir.',
      'Plan is running on optimal track': 'Der Plan läuft optimal',
      'Strength load, sleep, and energy intake are in balance.':
          'Kraftbelastung, Schlaf und Energieaufnahme sind im Gleichgewicht.',
      "Standard sports macros matched to today's workout.":
          'Standard-Sportmakros passend zum heutigen Training.',
      'Cancel wager & refund XP': 'Wette stornieren & XP erstatten',
      'SOLO WEEKLY TARGET': 'SOLO-WOCHENZIEL',
      'DIVISION STANDINGS ({count} RUNNERS)': 'LIGATABELLE ({count} LÄUFER)',
      'Earn {xp} XP to promote': 'Sammle {xp} XP für den Aufstieg',
      'TOP 5 promote': 'TOP 5 steigen auf',
      'CONNECTED': 'VERBUNDEN',
      'NOT CONNECTED': 'NICHT VERBUNDEN',
      'Paired': 'Gekoppelt',
      'Export .FIT': 'Export .FIT',
      'WATCHES & WEARABLES': 'UHREN & WEARABLES',
      "Today's open run": 'Heutiger freier Lauf',
      'Export pace and zones to watch': 'Tempo und Zonen auf Uhr exportieren',
      'Cloud sync is not configured in this build.':
          'Cloud-Sync ist in diesem Build nicht konfiguriert.',
      'Profile, plans, and settings are encrypted in the cloud. Workouts, GPS routes, and health/nutrition logs stay device-only.':
          'Profil, Pläne und Einstellungen sind in der Cloud verschlüsselt. Workouts, GPS-Routen und Gesundheits-/Ernährungsdaten bleiben nur auf dem Gerät.',
      'Upload profile, plans, and settings to cloud':
          'Profil, Pläne und Einstellungen in die Cloud hochladen',
      'Download profile, plans, and settings from cloud':
          'Profil, Pläne und Einstellungen aus der Cloud laden',
      'Sign in to sync your profile, training plans, and settings. Workouts, GPS routes, and health/nutrition logs remain device-only.':
          'Melde dich an, um Profil, Trainingspläne und Einstellungen zu synchronisieren. Workouts, GPS-Routen und Gesundheits-/Ernährungsdaten bleiben nur auf dem Gerät.',
      'Sign in with Google or Apple to keep your athlete profile, plans, and preferences synced across devices.':
          'Melde dich mit Google oder Apple an, um Athletenprofil, Pläne und Einstellungen geräteübergreifend zu synchronisieren.',
      'Sync now': 'Jetzt synchronisieren',
      'Restore from backup': 'Aus Backup wiederherstellen',
      'Cloud backup details': 'Cloud-Backup-Details',
      'View': 'Anzeigen',
      'Delete account and personal data':
          'Konto & personenbezogene Daten löschen',
      'Irreversible deletion of account and all data under Apple & GDPR rules':
          'Endgültige Löschung von Konto und allen Daten gemäß Apple & DSGVO',
      'CLOUD BACKUP & SYNC': 'CLOUD-BACKUP & SYNC',
      'Back up your athlete profile': 'Sichere dein Athletenprofil',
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
      'PLUS MEMBERSHIP ACTIVE': 'PLUS-MITGLIEDSCHAFT AKTIV',
      'RUNCYRA PLUS': 'RUNCYRA PLUS',
      'Ad-free experience & 2x XP boost active':
          'Werbefreies Erlebnis & 2x XP-Boost aktiv',
      'Upgrade to PRO or ELITE for boutique discounts and recurring rewards.':
          'Upgrade auf PRO oder ELITE für Boutique-Rabatte und wiederkehrende Belohnungen.',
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
      'BIOMETRICS': 'BIOMETRIE',
      'RECOVERY': 'REGENERATION',
      'SPEED': 'TEMPO',
      'WEIGHT': 'GEWICHT',
      'Speed: {speed}': 'Geschwindigkeit: {speed}',
      'Speed': 'Geschwindigkeit',
      'Endurance': 'Ausdauer',
      'Strength': 'Kraft',
      'Technique': 'Technik',
      'Mental': 'Mental',
      'Energy': 'Energie',
      'Morale': 'Moral',
      'RACE': 'RENNEN',
      'Calendar': 'Kalender',
      'Sponsor': 'Sponsor',
      'Achievements': 'Erfolge',
      'Daily Challenges': 'Tägliche Herausforderungen',
      '1st': '1.',
      '2nd': '2.',
      '3rd': '3.',
      'Sprint Intervals': 'Sprintintervalle',
      'Tempo Run': 'Tempolauf',
      'Weights & Gym': 'Gewichte & Fitness',
      'Technique Drills': 'Technikübungen',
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
      '110m Hurdles': '110m Hürden',
      'Discus Throw': 'Diskuswurf',
      'Pole Vault': 'Stabhochsprung',
      'Javelin Throw': 'Speerwurf',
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
      'Elevation Gain': 'Höhenmeter',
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
      'No achievements found': 'Keine Erfolge gefunden',
      'Race and complete training sessions to unlock honors and awards.':
          'Nimm an Rennen teil und absolviere Trainingseinheiten, um Ehrungen freizuschalten.',
      'Guild Fortress': 'Gildenfestung',
      'Meets': 'Meetings',
      'Simulate Meet': 'Meeting simulieren',
      'Prize Purse': 'Preisgeld',
      'Points Table': 'Punktetabelle',
      'Diamond League Champion': 'Diamond League Champion',
      'Congratulations! You won the Diamond Trophy.':
          'Glückwunsch! Du hast die Diamant-Trophäe gewonnen.',
      'Finish: {place} ({pts} pts, {prize})':
          'Ziel: {place} ({pts} Pkt., {prize})',
      'Hra': 'Spiel',
      'Active': 'Aktiv',
      'Manage': 'Verwalten',
      'Activate': 'Aktivieren',
      'Restore': 'Wiederherstellen',
      'Free Tier': 'Kostenlose Stufe',
      'Personal Bests': 'Persönliche Bestleistungen',
      'Equipment & Shoes': 'Ausrüstung & Schuhe',
      'Settings & Integrations': 'Einstellungen & Integrationen',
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
      'GUIDE & COMPLIANCE': 'LEITFADEN & COMPLIANCE',
      'Language change applies immediately across the app and training plan.':
          'Die Sprachänderung gilt sofort für die gesamte App und den Trainingsplan.',
      'You can change or cancel your subscription anytime in your Apple ID settings.':
          'Du kannst dein Abo jederzeit in den Apple-ID-Einstellungen ändern oder kündigen.',
      'You can change or cancel your subscription anytime in your Google Play account settings.':
          'Du kannst dein Abo jederzeit in den Google-Play-Kontoeinstellungen ändern oder kündigen.',
      'Subscription unlocks full biomechanics, 3D stadium, and unlimited AI coach.':
          'Das Abonnement schaltet volle Biomechanik, 3D-Stadion und unbegrenzten KI-Coach frei.',
      'Full Offline Mode': 'Vollständiger Offline-Modus',
      'Verify device again': 'Gerät erneut prüfen',
      'Your session expired. Verify your identity to unlock.':
          'Ihre Sitzung ist abgelaufen. Bestätigen Sie Ihre Identität zum Entsperren.',
      'Sign-out failed. Check your connection and try again.':
          'Abmeldung fehlgeschlagen. Prüfen Sie Ihre Verbindung und versuchen Sie es erneut.',
      'Too many failed attempts. Try again in {seconds} s.':
          'Zu viele Fehlversuche. Versuchen Sie es in {seconds} s erneut.',
      'Locked ({seconds} s)': 'Gesperrt ({seconds} s)',
      'Unlock app': 'App entsperren',
      'Show password': 'Passwort anzeigen',
      'Hide password': 'Passwort verbergen',
      'Clear text': 'Text löschen',
      'athlete profile updated': 'Athletenprofil aktualisiert',
      'Set your athlete profile, realistic capacity, and exact weekly windows so the coach can build a tailored plan automatically.':
          'Lege dein Athletenprofil, realistische Kapazität und feste Wochenfenster fest, damit der Coach automatisch einen passenden Plan erstellt.',
      'First tell the coach who you are, how much you can handle, and when you can actually train. The rest is calculated for you.':
          'Sag dem Coach zuerst, wer du bist, wie viel du verkraftest und wann du trainieren kannst. Der Rest wird automatisch berechnet.',
      '{count} active days': '{count} aktive Tage',
      'Pick only the essentials. The coach will derive the right planning style from them.':
          'Wähle nur das Wesentliche. Der Coach leitet daraus den passenden Planungsstil ab.',
      'Running is the main focus of the plan':
          'Laufen ist der Hauptfokus des Plans',
      'Cycling is the main focus of the plan':
          'Radfahren ist der Hauptfokus des Plans',
      'Combination of running and cycling':
          'Kombination aus Laufen und Radfahren',
      'Check only what is truly a priority right now. The coach will adapt workout types accordingly.':
          'Wähle nur aus, was jetzt wirklich Priorität hat. Der Coach passt die Einheitentypen entsprechend an.',
      'Reality matters most here. The more accurate your input, the better your sessions.':
          'Hier zählt Realität am meisten. Je genauer deine Angaben, desto besser die Einheiten.',
      'Set to 0 if you do not want to plan running right now.':
          'Auf 0 setzen, wenn du gerade kein Laufen planen möchtest.',
      'Set to 0 if you do not want cycling in your plan.':
          'Auf 0 setzen, wenn du kein Radfahren im Plan möchtest.',
      'What you can safely handle right now.':
          'Was du derzeit sicher bewältigen kannst.',
      'Current safe long ride distance.':
          'Aktuell sichere lange Ausfahrtdistanz.',
      'Select only realistic windows. Each selected window is one specific coach session slot.':
          'Wähle nur realistische Zeitfenster. Jedes gewählte Fenster ist ein konkreter Coach-Slot.',
      '{count} planned session slots': '{count} geplante Trainingsslots',
      'The coach fills every selected slot with a specific workout for that part of the day.':
          'Der Coach füllt jeden gewählten Slot mit einer konkreten Einheit für diese Tageszeit.',
      'Configure the factors that most affect safety and quality in the final days before your goal.':
          'Lege die Faktoren fest, die Sicherheit und Qualität der letzten Tage vor deinem Ziel am stärksten beeinflussen.',
      'The coach will be more conservative with progression, doubles, and workout substitutions.':
          'Der Coach geht vorsichtiger mit Steigerung, Doppeleinheiten und Ersatzeinheiten um.',
      'No race day set yet.': 'Noch kein Renntag festgelegt.',
      'The coach uses this to dial in your taper, final pre-race days, warm-up, and race-day script.':
          'Damit stimmt der Coach Taper, letzte Tage vor dem Rennen, Warm-up und Renntag-Ablauf ab.',
      'Plan a route with AI or explore the territory map.':
          'Plane eine Route mit KI oder erkunde die Gebietskarte.',
      'Once generated, the coach schedules today and the next 6 days based on your slots, goal, and activity history.':
          'Nach dem Erstellen plant der Coach heute und die nächsten 6 Tage anhand deiner Slots, Ziele und Historie.',
      'Easy run': 'Lockerer Lauf',
      'Recovery run': 'Regenerationslauf',
      'Tempo run': 'Tempolauf',
      'Long run': 'Langer Lauf',
      'Interval training': 'Intervalltraining',
      'Strength training': 'Krafttraining',
      'Endurance ride': 'Ausdauerausfahrt',
      'Z1–Z2 · Easy endurance': 'Z1–Z2 · Lockere Ausdauer',
      'Easy endurance': 'Lockere Ausdauer',
      'Moderate aerobic': 'Moderater aerober Bereich',
      'Threshold pace': 'Schwellentempo',
      'High intensity': 'Hohe Intensität',
      'Recovery phase': 'Erholungsphase',
      'Base phase': 'Grundlagenphase',
      'Build phase': 'Aufbauphase',
      'Peak phase': 'Spitzenphase',
      'Taper phase': 'Tapering-Phase',
      'Race phase': 'Wettkampfphase',
      'Transition phase': 'Übergangsphase',
      'Running': 'Laufen',
      'Run + Bike': 'Laufen + Rad',
      'First 5K': 'Erste 5 km',
      'Faster 5K': 'Schnellere 5 km',
      'Faster 10K': 'Schnellere 10 km',
      'Half marathon': 'Halbmarathon',
      'Ultra distance': 'Ultradistanz',
      'Cycling base': 'Rad-Grundlage',
      'Climbing block': 'Kletterblock',
      'Return to sport': 'Wiedereinstieg',
      'Conservative': 'Konservativ',
      'Polarized': 'Polarisiert',
      'Pyramidal': 'Pyramidal',
      'Threshold': 'Schwelle',
      'ACTIVITY': 'AKTIVITÄT',
      'Add Session Manually': 'Einheit manuell hinzufügen',
      'Alert when running ahead or behind target pace':
          'Warnung bei Abweichung vom Zieltempo',
      'Announce split time and pace delta each km':
          'Zwischenzeit und Tempoabweichung je km ansagen',
      'Apple account connected. Please complete your profile to continue.':
          'Apple-Konto verbunden. Bitte vervollständige dein Profil, um fortzufahren.',
      'Athlete name': 'Athletenname',
      'Choose the app language': 'App-Sprache wählen',
      'Choose your preferred language': 'Bevorzugte Sprache wählen',
      'Clear route': 'Route löschen',
      'Day': 'Tag',
      'Delete Training Session?': 'Trainingseinheit löschen?',
      'Discipline': 'Disziplin',
      'Easy recovery run Z1': 'Lockerer Regenerationslauf Z1',
      'Edit Session': 'Einheit bearbeiten',
      'Follow App Language': 'App-Sprache folgen',
      'Garmin sync failed: {error}':
          'Garmin-Synchronisierung fehlgeschlagen: {error}',
      'Garmin synced: {count} activities':
          'Garmin synchronisiert: {count} Aktivitäten',
      'Google account connected. Please complete your profile to continue.':
          'Google-Konto verbunden. Bitte vervollständige dein Profil, um fortzufahren.',
      'Import File (GPX, FIT, TCX)': 'Datei importieren (GPX, FIT, TCX)',
      'Intake Calculator': 'Aufnahme-Rechner',
      'Kilometer Split Cues': 'Kilometer-Zwischenzeit-Ansagen',
      'LIVE VOICE COACH': 'LIVE-SPRACHCOACH',
      'Last synced {time}': 'Zuletzt synchronisiert {time}',
      'Location (optional)': 'Ort (optional)',
      'Maps and loops for today\'s run':
          'Karten und Runden für den heutigen Lauf',
      'Month': 'Monat',
      'Name': 'Name',
      'Not synced yet': 'Noch nicht synchronisiert',
      'Pace Correction Cues': 'Tempo-Korrektur-Ansagen',
      'Post-Session Story': 'Story nach der Einheit',
      'Record Live GPS Activity': 'Live-GPS-Aktivität aufzeichnen',
      'Select a voice language or follow app language':
          'Sprache wählen oder App-Sprache folgen',
      'Share Story': 'Story teilen',
      'Speak pacing and interval cues during workouts':
          'Sagt Tempo- und Intervallhinweise während des Trainings an',
      'Sports Intelligence Reports': 'Sport-Analyseberichte',
      'Steady endurance run Z2': 'Gleichmäßiger Ausdauerlauf Z2',
      'Strava authorization': 'Strava-Autorisierung',
      'Strava sync failed: {error}':
          'Strava-Synchronisierung fehlgeschlagen: {error}',
      'Streaks & Meaning': 'Serien & Bedeutung',
      'Syncing': 'Synchronisiere',
      'Syncing Apple Watch': 'Apple Watch wird synchronisiert',
      'TTS voice and spoken coaching cues':
          'TTS-Stimme und gesprochene Hinweise',
      'Tempo run Z3–Z4': 'Tempolauf Z3–Z4',
      'Test': 'Test',
      'Today\'s workout saved as an easy recovery jog.':
          'Heutiges Training als lockerer Regenerationslauf gespeichert.',
      'Unable to start recording.': 'Aufzeichnung kann nicht gestartet werden.',
      'Updating Garmin connection': 'Garmin-Verbindung wird aktualisiert',
      'Updating Health connection': 'Health-Verbindung wird aktualisiert',
      'Updating Strava connection': 'Strava-Verbindung wird aktualisiert',
      'Voice Coach': 'Sprachcoach',
      'Voice Coach Language': 'Sprache des Sprachcoaches',
      'Week': 'Woche',
      'Workout Details': 'Trainingsdetails',
      '{service} sync failed: {error}':
          '{service}-Synchronisierung fehlgeschlagen: {error}',
      '{service} synced': '{service} synchronisiert',
      'Reduce motion': 'Bewegung reduzieren',
      'Minimize animations and blinking indicators across the app':
          'Minimiert Animationen und blinkende Indikatoren in der gesamten App',
      'Pause live updates': 'Live-Updates pausieren',
      'Pause auto-refreshing feeds and live telemetry timers':
          'Pausiert automatisch aktualisierte Feeds und Live-Telemetrie-Timer',
      'Pause auto-refresh': 'Automatische Aktualisierung pausieren',
      'Resume auto-refresh': 'Automatische Aktualisierung fortsetzen',
      'Zoom in': 'Vergrößern',
      'Zoom out': 'Verkleinern',
      'Add friend': 'Freund hinzufügen',
      'Scan athlete QR code': 'Athleten-QR-Code scannen',
      'Back to today': 'Zurück zu heute',
      'Territory details': 'Gebietsdetails',
      'Breathing massage stroke': 'Atem-Massagezug',
      'Toggle flashlight': 'Taschenlampe umschalten',
      'Customize widgets': 'Widgets anpassen',
      'Sync queue': 'Synchronisierungswarteschlange',
      'All changes synced': 'Alle Änderungen synchronisiert',
      'Cloud & Online Mode': 'Cloud- & Online-Modus',
      'Development Online Mode': 'Entwicklungs-Online-Modus',
      'Stand-alone mobile operation without cloud':
          'Eigenständiger mobiler Betrieb ohne Cloud',
      'Online cloud sync enabled': 'Online-Cloud-Synchronisierung aktiviert',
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
      'Automatic run sync': 'Automatische Lauf-Synchronisierung',
      'Activities, heart rate, and sleep':
          'Aktivitäten, Herzfrequenz und Schlaf',
      'App version': 'App-Version',
      'Privacy & Data (GDPR)': 'Datenschutz & Daten (DSGVO)',
      'Garmin Connect Authorization': 'Garmin-Connect-Autorisierung',
      '1. Click "Authorize" in the opened Garmin window.':
          '1. Klicke im geöffneten Garmin-Fenster auf "Authorize".',
      '2. Wait for redirect back to the app.':
          '2. Warte auf die Weiterleitung zurück zur App.',
      '3. Connection will complete automatically.':
          '3. Die Verbindung wird automatisch abgeschlossen.',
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
      'Settings & Connected Services': 'Einstellungen & verbundene Dienste',
      '{years} yrs': '{years} Jahre',
      'Change profile photo': 'Profilfoto ändern',
      'Edit name': 'Name bearbeiten',
      'Profile settings': 'Profileinstellungen',
      'Followers': 'Follower',
      'Search settings...': 'Einstellungen durchsuchen...',
      'Clear filter': 'Filter löschen',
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
      'AVG PACE': 'Ø TEMPO',
      'Active guided route {name}': 'Aktive geführte Route {name}',
      'Activity': 'Aktivität',
      'Auto-Pause active — waiting for movement':
          'Auto-Pause aktiv — warte auf Bewegung',
      'CADENCE': 'KADENZ',
      'ELEVATION': 'HÖHENMETER',
      'Elliptical': 'Crosstrainer',
      'Football': 'Fußball',
      'HEART RATE': 'HERZFREQUENZ',
      'Hide map': 'Karte ausblenden',
      'Hike': 'Wandern',
      'Hold to finish': 'Zum Beenden halten',
      'Live Beacon requires an active backend and internet connection.':
          'Live Beacon erfordert eine aktive Backend- und Internetverbindung.',
      'Mountain Bike': 'Mountainbike',
      'Movement resumed — tracking continues':
          'Bewegung erkannt — Aufzeichnung läuft weiter',
      'No gear selected': 'Keine Ausrüstung gewählt',
      'PACE': 'TEMPO',
      '{dist} left in interval': 'Noch {dist} im Intervall',
      '{dist} remaining!': 'Noch {dist} übrig!',
      'Resumed unfinished workout ({dist}). Tap Resume.':
          'Unvollendetes Training fortgesetzt ({dist}). Tippe auf Fortsetzen.',
      'Off route ({dist}). Return to line.':
          'Abseits der Route ({dist}). Zurück zur Linie.',
      'Rep {index}/{total}': 'Intervall {index}/{total}',
      'Ride': 'Radfahren',
      'Rowing': 'Rudern',
      'Run': 'Laufen',
      'Select active shoes or bike for recording':
          'Aktive Schuhe oder Fahrrad für Aufzeichnung wählen',
      'Select interval workout': 'Intervalltraining wählen',
      'Select saved route or import GPX':
          'Gespeicherte Route wählen oder GPX importieren',
      'Show map': 'Karte anzeigen',
      'Skating': 'Skaten',
      'Skiing': 'Skifahren',
      'Snowboarding': 'Snowboarden',
      'Strength Training': 'Krafttraining',
      'Swim': 'Schwimmen',
      'Switch map to dark mode': 'Karte in Dunkelmodus umschalten',
      'Switch map to light mode': 'Karte in Hellmodus umschalten',
      'TIME': 'ZEIT',
      'Trail Run': 'Trailrun',
      'Voice AI coach disabled': 'Sprach-AI-Coach deaktiviert',
      'Voice AI coach enabled (splits & pace cues)':
          'Sprach-AI-Coach aktiviert (Splits & Tempohinweise)',
      'Walk': 'Gehen',
      'Warning, you are off the planned route!':
          'Achtung, du bist abseits der geplanten Route!',
      'Workout': 'Training',
      'Workout options': 'Trainingsoptionen',
      'Yoga': 'Yoga',
      '{count} splits': '{count} Splits',
      'Add all ({count})': 'Alle hinzufügen ({count})',
      'Amount': 'Menge',
      'Camera is unavailable or missing permission.':
          'Kamera ist nicht verfügbar oder es fehlt die Berechtigung.',
      'Camera unavailable: {error}': 'Kamera nicht verfügbar: {error}',
      'Carbs': 'Kohlenhydrate',
      'Clear search': 'Suche löschen',
      'Cookbook': 'Kochbuch',
      'Could not recognize the food — try e.g. "2 eggs, oats, banana".':
          'Lebensmittel nicht erkannt — versuche z. B. "2 Eier, Haferflocken, Banane".',
      'Custom': 'Eigene',
      'Default dose': 'Standarddosis',
      'Default drink size': 'Standardgetränkegröße',
      'Dose': 'Dosis',
      'Enter a valid numeric EAN/UPC code.':
          'Gib einen gültigen numerischen EAN/UPC-Code ein.',
      'Enter barcode manually': 'Barcode manuell eingeben',
      'This field is required.': 'Dieses Feld ist erforderlich.',
      'Endurance & running system': 'Ausdauer- & Laufsystem',
      'Personalized training, heart rate zone analysis, and recovery tracking.':
          'Personalisiertes Training, Herzfrequenzzonen-Analyse und Erholungs-Tracking.',
      'Cloud backup restored!': 'Cloud-Backup wurde wiederhergestellt!',
      'Apple User': 'Apple-Nutzer',
      'Google User': 'Google-Nutzer',
      'Already have a RUNCYRA account?': 'Hast du bereits ein RUNCYRA-Konto?',
      'Sign in with Google or Apple to restore your data or create a new profile.':
          'Melde dich mit Google oder Apple an, um deine Daten wiederherzustellen oder ein neues Profil zu erstellen.',
      'By continuing, you agree to the ': 'Mit dem Fortfahren stimmst du den ',
      ' and ': ' und ',
      'Error loading profile: {error}':
          'Fehler beim Laden des Profils: {error}',
      'Active rest, sleep, and recovery':
          'Aktive Erholung, Schlaf und Regeneration',
      'Standard training plan restored.':
          'Standard-Trainingsplan wiederhergestellt.',
      'Mode "{mode}" activated.': 'Modus „{mode}“ aktiviert.',
      'Plan target paces sped up by {delta} {unit}.':
          'Zieltempos im Plan um {delta} {unit} beschleunigt.',
      'Plan target paces slowed down by {delta} {unit}.':
          'Zieltempos im Plan um {delta} {unit} verlangsamt.',
      'No race': 'Kein Wettkampf',
      'Add another': 'Weiteren hinzufügen',
      'Fat': 'Fett',
      'Favorites': 'Favoriten',
      'Hide technical details': 'Technische Details ausblenden',
      'Library': 'Bibliothek',
      'Library is empty for this category.':
          'Die Bibliothek ist für diese Kategorie leer.',
      'Library quick-add': 'Schnellauswahl aus Bibliothek',
      'Lookup': 'Suchen',
      'Meal slot': 'Mahlzeit',
      'No favorites saved yet.': 'Noch keine Favoriten gespeichert.',
      'Open fitness cookbook': 'Fitness-Kochbuch öffnen',
      'Photo captured — dictate or type the ingredients (e.g. "chicken breast, rice, avocado").':
          'Foto aufgenommen — Zutaten diktieren oder eingeben (z. B. "Hähnchenbrust, Reis, Avocado").',
      'Photograph a meal or label': 'Mahlzeit oder Etikett fotografieren',
      'Point the camera at a barcode': 'Kamera auf einen Barcode richten',
      'Protein': 'Protein',
      'Quick AI meal log': 'Schnelles KI-Mahlzeitenprotokoll',
      'Recent': 'Zuletzt',
      'Recipe': 'Rezept',
      'Recipe template • quick-log ready': 'Rezeptvorlage • bereit',
      'Recognize': 'Erkennen',
      'Report issue': 'Problem melden',
      'Report submitted successfully. Thank you!':
          'Bericht erfolgreich gesendet. Danke!',
      'Review recognized ingredients and add them in one tap':
          'Erkannte Zutaten prüfen und mit einem Tipp hinzufügen',
      'Scan': 'Scannen',
      'Search': 'Suchen',
      'Section temporarily unavailable':
          'Bereich vorübergehend nicht verfügbar',
      'Sent': 'Gesendet',
      'Show technical details': 'Technische Details anzeigen',
      'Text recognition failed — type or dictate the ingredients manually.':
          'Texterkennung fehlgeschlagen — Zutaten manuell eingeben oder diktieren.',
      'This section encountered an unexpected issue.':
          'In diesem Bereich ist ein unerwartetes Problem aufgetreten.',
      'Timing': 'Zeitpunkt',
      'Turn off flashlight': 'Taschenlampe ausschalten',
      'Turn on flashlight': 'Taschenlampe einschalten',
      'Voice meal entry': 'Spracheingabe für Mahlzeiten',
      'Volume': 'Volumen',
      'e.g. "3 eggs, 2 slices of bread and a banana"...':
          'z. B. "3 Eier, 2 Scheiben Brot und eine Banane"...',
      'e.g. 8594001234567': 'z. B. 8594001234567',
      'A clean coach-picked session for this week.':
          'Eine klare Coach-Einheit für diese Woche.',
      'Analysis': 'Analyse',
      'Apply': 'Anwenden',
      'Athlete behavior': 'Athletenverhalten',
      'Coach focus': 'Coach-Fokus',
      'Coach horizon exported into the training calendar.':
          'Coach-Ausblick in den Trainingskalender exportiert.',
      'Coach week exported into the training calendar.':
          'Coach-Woche in den Trainingskalender exportiert.',
      'Decision engine': 'Entscheidungs-Engine',
      'FRI': 'FR',
      'Generate coach week': 'Coach-Woche erstellen',
      'MON': 'MO',
      'Model: {model} · Readiness {score}/100':
          'Modell: {model} · Bereitschaft {score}/100',
      'Outlook': 'Ausblick',
      'Performance room': 'Leistungsraum',
      'Plan a route on the map and save it for live navigation':
          'Route auf der Karte planen und für Live-Navigation speichern',
      'Plan mode': 'Planmodus',
      'Readiness cockpit': 'Bereitschafts-Cockpit',
      'Route planning & maps': 'Routenplanung & Karten',
      'Run / week': 'Lauf / Woche',
      'SAT': 'SA',
      'SUN': 'SO',
      'Sharpen readiness': 'Bereitschaft schärfen',
      'Show active territory and captured segments':
          'Aktive Gebiete und eroberte Segmente anzeigen',
      'Signal intelligence': 'Signal-Intelligenz',
      'Sync to calendar': 'Mit Kalender syncen',
      'Synced': 'Synchronisiert',
      'THU': 'DO',
      'TUE': 'DI',
      'Update readiness': 'Bereitschaft aktualisieren',
      'WED': 'MI',
      'Week control': 'Wochensteuerung',
      'Weekly overview': 'Wochenübersicht',
      '{count} days': '{count} Tage',
      'NOTIFICATIONS & REMINDERS': 'BENACHRICHTIGUNGEN & ERINNERUNGEN',
      'Manage permission status, reminder categories, daily training time, and quiet hours.':
          'Verwalte Berechtigungsstatus, Erinnerungskategorien, tägliche Trainingszeit und Ruhezeiten.',
      'System Permissions': 'Systemberechtigungen',
      'Allowed by the OS for alerts and reminders':
          'Vom System für Hinweise und Erinnerungen erlaubt',
      'Tap to enable notifications in system settings':
          'Tippe, um Benachrichtigungen in den Systemeinstellungen zu aktivieren',
      'Allowed': 'Erlaubt',
      'Not allowed': 'Nicht erlaubt',
      'Notifications enabled': 'Benachrichtigungen aktiviert',
      'Notifications remain disabled in system settings.':
          'Benachrichtigungen bleiben in den Systemeinstellungen deaktiviert.',
      'Training Reminders': 'Trainingserinnerungen',
      'Daily prompt for your planned workout':
          'Täglicher Hinweis auf dein geplantes Training',
      'AI Plan Adaptations': 'KI-Plananpassungen',
      'Alerts when your coach adjusts the schedule':
          'Hinweise, wenn dein Coach den Plan anpasst',
      'Weekly Summary': 'Wochenzusammenfassung',
      'Sunday evening performance recap':
          'Sonntagabend-Rückblick auf deine Leistung',
      'Cycle Reminders': 'Zykluserinnerungen',
      'Phase-aware load and recovery guidance':
          'Phasengerechte Belastungs- und Erholungshinweise',
      'Reminder when new daily challenges reset':
          'Erinnerung, wenn neue tägliche Herausforderungen starten',
      'Reminder Time': 'Erinnerungszeit',
      'Default time for daily workout reminders':
          'Standardzeit für tägliche Trainingserinnerungen',
      'Quiet Hours': 'Ruhezeiten',
      'Defer reminders scheduled during rest hours':
          'Verschiebt Erinnerungen während der Ruhezeit',
      'Quiet Hours Window': 'Ruhezeit-Fenster',
      'Quiet Hours Start': 'Beginn der Ruhezeit',
      'Quiet Hours End': 'Ende der Ruhezeit',
      'Tap to change start and end hours':
          'Tippe, um Start- und Endstunde zu ändern',
      'Move': 'Verschieben',
      'Workout moved': 'Training verschoben',
      'Workouts swapped': 'Trainings getauscht',
      'Upgrade plan': 'Tarif upgraden',
      'Store unavailable. Please try again later.':
          'Der Store ist derzeit nicht verfügbar. Bitte versuche es später erneut.',
      'Could not load store prices.':
          'Store-Preise konnten nicht geladen werden.',
      'Workout skipped': 'Training übersprungen',
      'Planned': 'Geplant',
      'Distance (km)': 'Distanz (km)',
      'Distance (mi)': 'Distanz (mi)',
      'Average Pace (min/km)': 'Durchschnittstempo (min/km)',
      'Average Pace (min/mi)': 'Durchschnittstempo (min/mi)',
      'Elevation Gain (m)': 'Höhenmeter (m)',
      'Elevation Gain (ft)': 'Höhenmeter (ft)',
      'Loading': 'Wird geladen',
      'Skip to main content': 'Zum Hauptinhalt springen',
      'Skip to training content': 'Zum Trainingsinhalt springen',
      'Primary navigation': 'Hauptnavigation',
      'Section navigation': 'Bereichsnavigation',
      'Main content': 'Hauptinhalt',
      'Context menu': 'Kontextmenü',
      'Assign race talent slot': 'Wettkampftalent-Platz zuweisen',
      'Halo blur': 'Halo-Weichzeichnung',
      'Glass opacity': 'Glasdeckkraft',
      'Metric font size': 'Schriftgröße der Metrik',
      'Training sections': 'Trainingsbereiche',
      'Overview': 'Übersicht',
      'Distance': 'Distanz',
      'Duration': 'Dauer',
      'Power': 'Leistung',
      'Heart Rate': 'Herzfrequenz',
      'Calories': 'Kalorien',
      'Delete Activity': 'Aktivität löschen',
      'All': 'Alle',
      'Write a comment...': 'Kommentar schreiben...',
      'Upgrade': 'Upgrade',
      'Training Label': 'Trainingsbezeichnung',
      'Search ingredient database...': 'Zutatendatenbank durchsuchen...',
      'Search chicken, oats, sweet, pasta...':
          'Hähnchen, Hafer, Süßes, Pasta suchen...',
      'Schedule': 'Zeitplan',
      'Saved': 'Gespeichert',
      'Save 1 serving': '1 Portion speichern',
      'Required': 'Erforderlich',
      'Primary metric': 'Hauptmetrik',
      'Post-Workout Story': 'Story nach dem Training',
      'Notes': 'Notizen',
      'Ingredients': 'Zutaten',
      'HRV': 'HRV',
      'Failed to send message': 'Nachricht konnte nicht gesendet werden',
      'Equipment': 'Ausrüstung',
      'Edit Workout': 'Training bearbeiten',
      'Critical Power (CP)': 'Kritische Leistung (CP)',
      'Contact support': 'Support kontaktieren',
      'Rotate left': 'Nach links drehen',
      'Rotate right': 'Nach rechts drehen',
      'Tilt up': 'Nach oben neigen',
      'Tilt down': 'Nach unten neigen',
      'Pause animation': 'Animation pausieren',
      'Resume animation': 'Animation fortsetzen',
      'Reset view': 'Ansicht zurücksetzen',
      'Strava is not connected. Connect your account in settings.':
          'Strava ist nicht verbunden. Verbinde dein Konto in den Einstellungen.',
      'Strava synced: {count} new workouts.':
          'Strava synchronisiert: {count} neue Trainings.',
      'time': 'Zeit',
      'All sports': 'Alle Sportarten',
      'Walking': 'Gehen',
      'Swimming': 'Schwimmen',
      'Hiking trails': 'Wanderwege',
      'Claimed territories': 'Eingenommene Gebiete',
      'Rival territories': 'Rivalengebiete',
      'Dark map mode': 'Dunkler Kartenmodus',
      'Search place or area': 'Ort oder Region suchen',
      'Search place or area...': 'Ort oder Region suchen...',
      'Territory': 'Gebiet',
      'Territory conquest': 'Gebietseroberung',
      '{label} • {area} • #{rank}': '{label} • {area} • #{rank}',
      '{label} • #{rank}': '{label} • #{rank}',
      'Light map': 'Helle Karte',
      'Dark map': 'Dunkle Karte',
      'Loading routes...': 'Routen werden geladen...',
      '{count} routes • {dist}': '{count} Routen • {dist}',
      'Show all': 'Alle anzeigen',
      'Route Planner': 'Routenplaner',
      'Rest day or no workout': 'Ruhetag oder kein Training',
      'Coach can schedule {count} sessions here':
          'Der Coach kann hier {count} Einheiten planen',
      'Coach uses priority to pick the main taper and race-week focus.':
          'Der Coach wählt nach Priorität den Haupt-Taper und den Fokus der Rennwoche.',
      'Muscles & Strength': 'Muskeln & Kraft',
      'Close search': 'Suche schließen',
      'Search log': 'Protokoll durchsuchen',
      'Search run or note': 'Lauf oder Notiz suchen',
      'Search run or note...': 'Lauf oder Notiz suchen...',
      'Average': 'Durchschnitt',
      'Set monthly volume goal': 'Monatliches Umfangsziel festlegen',
      'Set weekly volume goal': 'Wöchentliches Umfangsziel festlegen',
      'Goal reached!': 'Ziel erreicht!',
      'Ahead +{dist}': 'Vorsprung +{dist}',
      'Behind {dist}': 'Rückstand {dist}',
      'On goal pace': 'Auf Zielkurs',
      '{dist} remaining': 'Noch {dist}',
      '{goal} {dist}, tap to edit': '{goal} {dist}, zum Bearbeiten tippen',
      'Monthly goal': 'Monatsziel',
      '{pct}% complete': '{pct} % erreicht',
      'Adjust monthly goal in mi': 'Monatsziel in mi anpassen',
      'Adjust monthly goal in km': 'Monatsziel in km anpassen',
      'Adjust weekly goal in mi': 'Wochenziel in mi anpassen',
      'Adjust weekly goal in km': 'Wochenziel in km anpassen',
      'No activities yet': 'Noch keine Aktivitäten',
      'Tap the + button above to log your first run or sync your Strava account.':
          'Tippe oben auf +, um deinen ersten Lauf einzutragen oder dein Strava-Konto zu synchronisieren.',
      'No activities match the filter':
          'Keine Aktivitäten entsprechen dem Filter',
      'DISTANCE & TIME': 'DISTANZ & ZEIT',
      '+{m} m elevation gain': '+{m} m Höhenmeter',
      'Flat terrain': 'Flaches Gelände',
      'HEART RATE & LOAD': 'HERZFREQUENZ & BELASTUNG',
      'PERCEIVED EFFORT': 'GEFÜHLTE ANSTRENGUNG',
      'Effort {rpe}/10': 'Anstrengung {rpe}/10',
      'No HR sensor': 'Kein HF-Sensor',
      'GEAR & TYPE': 'AUSRÜSTUNG & TYP',
      'Race': 'Wettkampf',
      'All-out race': 'Vollgas-Wettkampf',
      'Regular workout': 'Normales Training',
      '🏁 {label}': '🏁 {label}',
      'Aerobic': 'Aerob',
      'Tempo': 'Tempo',
      'Base': 'Grundlage',
      'Monthly volume goal': 'Monatliches Umfangsziel',
      'Weekly volume goal': 'Wöchentliches Umfangsziel',
      'Track ongoing mileage progress against the month pace.':
          'Verfolge deinen Kilometerfortschritt im Vergleich zum Monatstempo.',
      'Goal appears in the weekly overview and WidgetKit card.':
          'Das Ziel erscheint in der Wochenübersicht und auf der WidgetKit-Karte.',
      'Target distance ({unit})': 'Zieldistanz ({unit})',
      'Delete goal?': 'Ziel löschen?',
      'Are you sure you want to remove the saved volume goal?':
          'Möchtest du das gespeicherte Umfangsziel wirklich entfernen?',
      'Delete goal': 'Ziel löschen',
      'Save goal': 'Ziel speichern',
      'REST': 'PAUSE',
      'Balanced': 'Ausgewogen',
      'Record options': 'Eintragsoptionen',
      'Sort equipment': 'Ausrüstung sortieren',
      'Equipment item actions': 'Aktionen für Ausrüstungsteil',
      'Connection options': 'Verbindungsoptionen',
      'Use arrow keys to pan, plus or minus to zoom':
          'Pfeiltasten zum Verschieben, Plus oder Minus zum Zoomen verwenden',
      'Interactive map': 'Interaktive Karte',
      'Route planner map': 'Routenplaner-Karte',
      'Route preview map': 'Routenvorschau-Karte',
      'Live spectator tracking map': 'Live-Zuschauerkarte',
      'Masked route preview map': 'Maskierte Routenvorschau-Karte',
      'Workout route map': 'Trainingsrouten-Karte',
      'Privacy zone map': 'Datenschutzzonen-Karte',
      'Ghost duel comparison map': 'Geist-Duell-Vergleichskarte',
      'Map layers': 'Kartenebenen',
      'Align north': 'Nach Norden ausrichten',
      'Discard recovery checkpoint?': 'Wiederherstellungspunkt verwerfen?',
      'This permanently deletes the interrupted workout checkpoint and cannot be undone.':
          'Dadurch wird der unterbrochene Trainingsstand dauerhaft gelöscht.',
      'Confirm training purchase?': 'Trainingskauf bestätigen?',
      'Start "{name}" for {cost} coins?': '"{name}" für {cost} Münzen starten?',
      'Sign sponsor contract?': 'Sponsorvertrag unterzeichnen?',
      'Upgrade structure?': 'Gebäude aufwerten?',
      'Upgrade {name} to Level {level} for {cost} stamina points?':
          '{name} für {cost} Ausdauerpunkte auf Stufe {level} aufwerten?',
      'Delete set?': 'Satz löschen?',
      'Remove set #{number} from {exercise}?':
          'Satz Nr. {number} aus {exercise} entfernen?',
      'Refund talent rank?': 'Talentrang erstatten?',
      'Refund {points} from "{name}" for {coins}?':
          '{points} aus "{name}" für {coins} erstatten?',
      'Refund': 'Erstatten',
      'Load talent preset?': 'Talentvorlage laden?',
      'Load "{name}" for {cost} coins? Current build ranks will be replaced.':
          '"{name}" für {cost} Münzen laden? Aktuelle Talentränge werden ersetzt.',
      'Load "{name}" and replace your current build ranks?':
          '"{name}" laden und aktuelle Talentränge ersetzen?',
      'Remove route stop?': 'Routenstopp entfernen?',
      'Remove "{name}" from this itinerary?':
          '"{name}" aus dieser Route entfernen?',
      'Delete stop': 'Stopp löschen',
    },
    'es': <String, String>{
      'Quick add': 'Añadir rápido',
      'Verification failed. Please try again.':
          'La verificación falló. Inténtalo de nuevo.',
      'Browse popular meals, filter them, save 1 serving to Library and log them fast.':
          'Explora comidas populares, fíltralas, guarda 1 ración en la Biblioteca y regístralas rápido.',
      'Build a complete item from ingredients and exact amounts':
          'Crea un elemento completo con ingredientes y cantidades exactas',
      'No recent {category}s yet.':
          'Aún no hay elementos recientes ({category}).',
      'Searching food': 'Buscando alimento',
      'Normal': 'Normal',
      'Illness': 'Enfermedad',
      'Injury': 'Lesión',
      'Vacation': 'Vacaciones',
      'Taper': 'Puesta a punto (Taper)',
      'Standard progression toward your goal race.':
          'Progresión estándar hacia tu carrera objetivo.',
      'Disables intensity, prioritizes rest and safe return.':
          'Desactiva la intensidad y prioriza el descanso y el regreso seguro.',
      'Replaces impact runs with gentle recovery and mobility.':
          'Reemplaza las carreras de impacto por recuperación suave y movilidad.',
      'Reduces volume by 30% to maintain fitness while traveling.':
          'Reduce el volumen un 30 % para mantener la forma en viaje.',
      'Reduces volume by 25% while keeping short strides.':
          'Reduce el volumen un 25 % manteniendo rectas cortas.',
      'Cycling cadence': 'Cadencia en bici',
      'Cycling': 'Ciclismo',
      'Marathon': 'Maratón',
      'Duathlon': 'Duatlón',
      'Units': 'Unidades',
      'Metric (km)': 'Métrico (km)',
      'Imperial (mi)': 'Imperial (mi)',
      'Choose metric (km, min/km) or imperial (mi, min/mi) units.':
          'Elige unidades métricas (km, min/km) o imperiales (mi, min/mi).',
      'Product name': 'Nombre del producto',
      'Calories (kcal)': 'Calorías (kcal)',
      'Protein (g)': 'Proteína (g)',
      'Carbs (g)': 'Carbohidratos (g)',
      'Fat (g)': 'Grasa (g)',
      'Enter calories or macros before saving.':
          'Introduce las calorías o macros antes de guardar.',
      'Enter valid non-negative numbers.':
          'Introduce números válidos no negativos.',
      'Save item': 'Guardar alimento',
      'This barcode is not in the nutrition database yet. Enter its name and macros before saving.':
          'Este código de barras aún no está en la base de datos. Introduce el nombre y macros antes de guardar.',
      'STARTER BUNDLE': 'PAQUETE INICIAL',
      'One-time bundle': 'Paquete único',
      'Loading store prices...': 'Cargando precios de la tienda...',
      'Failed to load chats': 'Error al cargar los chats',
      'Failed to load messages': 'Error al cargar los mensajes',
      'Adjust based on current fatigue': 'Ajustar según la fatiga actual',
      'How should I adjust today’s run based on fatigue?':
          '¿Cómo debo ajustar la carrera de hoy según la fatiga?',
      'Sleep & HRV': 'Sueño y VFC',
      'Morning readiness for training': 'Preparación matutina para entrenar',
      'What do my HRV and sleep quality say?':
          '¿Qué indican mi VFC y mi calidad de sueño?',
      'Race Pace': 'Ritmo de carrera',
      'Pacing and effort distribution': 'Ritmo y distribución del esfuerzo',
      'Suggest an optimal pace for my next race':
          'Sugiere un ritmo óptimo para mi próxima carrera',
      'AI TRAINING COACH': 'ENTRENADOR IA',
      'Training Consultant': 'Consultor de entrenamiento',
      'Physiology, training zones, and recovery in one place.':
          'Fisiología, zonas de entrenamiento y recuperación en un solo lugar.',
      'Give me a tough challenge for today!': '¡Dame un reto difícil para hoy!',
      'What are my weak spots and what should I focus on?':
          '¿Cuáles son mis puntos débiles y en qué debo centrarme?',
      'What is my ACWR ratio and what does it mean?':
          '¿Cuál es mi relación ACWR y qué significa?',
      'Copied': 'Copiado',
      'Copy': 'Copiar',
      'Beginner (0–15 km/week)': 'Principiante (0–15 km/semana)',
      'Regular runner (15–45 km/week)': 'Corredor habitual (15–45 km/semana)',
      'Competitive racer (45+ km/week)': 'Corredor competitivo (45+ km/semana)',
      'Could not connect to Apple Health or GPS. You can enable it anytime in Settings.':
          'No se pudo conectar con Apple Health o GPS. Puedes activarlo en cualquier momento en Ajustes.',
      'Skip': 'Omitir',
      'Preparing plan...': 'Preparando plan...',
      'Enter app': 'Entrar en la app',
      'Continue': 'Continuar',
      'Running telemetry': 'Telemetría de carrera',
      'of the next generation': 'de próxima generación',
      'Combining Garmin predictions, Whoop biometrics, and calm precision on every kilometer.':
          'Combina predicciones Garmin, biometría Whoop y precisión en cada kilómetro.',
      'Real-time physiologically adjusted pace based on the Minetti gradient model.':
          'Ritmo ajustado fisiológicamente en tiempo real según el modelo de pendiente de Minetti.',
      'Whoop Day Strain & Recovery': 'Whoop Day Strain y Recuperación',
      'Autonomous strain target (0–21) computed from heart rate variability (HRV).':
          'Objetivo autónomo de esfuerzo (0–21) calculado desde la variabilidad de la frecuencia cardíaca (VFC).',
      '5K, 10K, half marathon, and marathon race time predictions calibrated to your training.':
          'Predicciones de 5K, 10K, media maratón y maratón calibradas a tu entrenamiento.',
      'PRIVACY & DATA': 'PRIVACIDAD Y DATOS',
      'Your data belongs only to you': 'Tus datos son solo tuyos',
      'All routes, heart rate, and sleep telemetry stay exclusively in encrypted storage on your device.':
          'Todas las rutas, frecuencia cardíaca y datos de sueño permanecen cifrados en tu dispositivo.',
      'Encrypted local AES-256 storage': 'Almacenamiento local cifrado AES-256',
      'Routes and data are never sent to ad brokers.':
          'Las rutas y datos nunca se envían a terceros publicitarios.',
      'Automatic Apple Health import': 'Importación automática de Apple Health',
      'Resting heart rate, sleep debt, and morning HRV for recovery calculations.':
          'Frecuencia cardíaca en reposo, deuda de sueño y VFC matutina para calcular la recuperación.',
      'Background GPS recording': 'Grabación GPS en segundo plano',
      'Accurate pace and kilometer split tracking even while the screen is locked.':
          'Seguimiento preciso de ritmo y parciales por kilómetro incluso con la pantalla bloqueada.',
      'Apple Health connected': 'Apple Health conectado',
      'Connecting...': 'Conectando...',
      'Enable Apple Health & GPS': 'Activar Apple Health y GPS',
      'PHYSIOLOGICAL CALIBRATION': 'CALIBRACIÓN FISIOLÓGICA',
      'Profile calibration': 'Calibración del perfil',
      'Algorithms tailor race time estimates and strain zones to your current fitness.':
          'Los algoritmos ajustan las predicciones de carrera y zonas de carga a tu estado físico.',
      'RUNNING EXPERIENCE': 'EXPERIENCIA CORRIENDO',
      'MAIN GOAL / RACE': 'OBJETIVO PRINCIPAL / CARRERA',
      'Fitness & speed': 'Forma física y velocidad',
      'WEEKLY TARGET VOLUME': 'VOLUMEN SEMANAL OBJETIVO',
      ' km / week': ' km / semana',
      'STATUS: READY': 'ESTADO: LISTO',
      'Everything is ready': 'Todo está listo',
      'Lace up, grab your headphones, and run. Your 8-week starter plan, map, and predictions are ready for the first kilometer.':
          'Ponte las zapatillas y sal a correr. Tu plan inicial de 8 semanas, mapa y predicciones están listos.',
      'WEEKLY GOAL': 'OBJETIVO SEMANAL',
      '{km} km / week': '{km} km / semana',
      'STARTER PLAN': 'PLAN INICIAL',
      '8 weeks • {goal}': '8 semanas • {goal}',
      'Apple Health & WidgetKit active': 'Apple Health y WidgetKit activos',
      'WidgetKit & Live Activities active':
          'WidgetKit y Live Activities activos',
      'Add the RunCyra widget to your Lock Screen and Home Screen.':
          'Añade el widget RunCyra a tu pantalla de bloqueo e inicio.',
      'Unlock full AI pace analysis, satellite maps, and ad-free 9:16 stickers.':
          'Desbloquea análisis IA de ritmo, mapas satelitales y stickers 9:16 sin anuncios.',
      'View Runcyra Pro plans': 'Ver planes Runcyra Pro',
      'No target race': 'Sin carrera objetivo',
      'Athletics': 'Atletismo',
      'Training': 'Entrenamiento',
      'Nutrition': 'Nutrición',
      'Profile': 'Perfil',
      'Settings': 'Ajustes',
      'Language': 'Idioma',
      'ABOUT': 'ACERCA DE',
      'Sign out': 'Cerrar sesión',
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
      'Send': 'Enviar',
      'Notifications': 'Notificaciones',
      'Play voice message': 'Reproducir mensaje de voz',
      'Stop voice playback': 'Detener reproducción de voz',
      'Enter fullscreen': 'Pantalla completa',
      'Collapse': 'Contraer',
      'Expand': 'Expandir',
      'Bookmark': 'Guardar',
      'Favourite': 'Favorito',
      'Scan code': 'Escanear código',
      'Connection': 'Conexión',
      'Sensors': 'Sensores',
      'Previous month': 'Mes anterior',
      'Next month': 'Mes siguiente',
      'Confirm': 'Confirmar',
      'Previous': 'Anterior',
      'Next': 'Siguiente',
      'Next week': 'Semana siguiente',
      'Previous day': 'Día anterior',
      'Next day': 'Día siguiente',
      'Fantasy pick': 'Elección fantasy',
      'Presets': 'Ajustes guardados',
      'Reset': 'Restablecer',
      'Open': 'Abrir',
      'Decrease': 'Reducir',
      'Increase': 'Aumentar',
      'Decrease {label}': 'Reducir {label}',
      'Increase {label}': 'Aumentar {label}',
      'Delete {name}': 'Eliminar {name}',
      'Remove {name}': 'Quitar {name}',
      'Water': 'Agua',
      'Weight': 'Peso',
      'Reps': 'Repeticiones',
      // Bulk UI localisation pass.
      '36h Carb Load Strategy': 'Estrategia de carga de carbohidratos 36h',
      '9:16 AI REEL / STORY STUDIO': '9:16 ESTUDIO AI DE REELS / STORIES',
      'A coach week should be staged, not merely survived.':
          'Una semana de entrenador se dirige, no simplemente se sobrevive.',
      'A day arranged around leverage, not around empty hours.':
          'Un día construido en torno a lo que tiene impacto, no en torno a horas vacías.',
      'A premium progression system for PBs, calibrated by event type and current performance banding.':
          'Un sistema premium de progresión para PBs, calibrado según el tipo de prueba y tu banda de rendimiento actual.',
      'A strong activity detail should not stop at interpretation. It should make the next smart action obvious.':
          'Un buen detalle de actividad no debería quedarse en la interpretación. Debería hacer obvio el siguiente paso inteligente.',
      'A strong plan is not just physiologically smart. It also survives real weeks, protects key sessions, and recovers quickly when things slip.':
          'Un buen plan no solo es inteligente a nivel fisiológico. También sobrevive a semanas reales, protege las sesiones clave y se recupera rápido cuando algo se tuerce.',
      'ATHLETICS PB STORY': 'HISTORIA PB DE ATLETISMO',
      'Accept Result': 'Aceptar resultado',
      'Acceptable Use': 'Uso aceptable',
      'Acceptance of Terms': 'Aceptación de los términos',
      'Action Steps': 'Pasos a seguir',
      'Active Source Layer': 'Capa de fuentes activa',
      'Activity Feed': 'Feed de actividad',
      'just now': 'hace un momento',
      'Activity saved to training log':
          'Actividad guardada en el registro de entrenamiento',
      'Adaptation opportunities': 'Oportunidades de adaptación',
      'Adaptation scorecard': 'Balance de adaptación',
      'Add Record': 'Añadir registro',
      'Add another discipline': 'Añadir otra disciplina',
      'Add your own item to the database and library':
          'Añade tu propio elemento a la base de datos y la biblioteca',
      'Advanced Metrics': 'Métricas avanzadas',
      'Anytime': 'En cualquier momento',
      'Apple Watch can flow in cleanly through Apple Health. Garmin and COROS can feed the same dashboard too when they sync into Apple Health or Health Connect.':
          'El Apple Watch se integra sin problemas a través de Apple Health. Garmin y COROS también pueden alimentar el mismo panel si se sincronizan con Apple Health o Health Connect.',
      'Athlete Academy': 'Academia del atleta',
      'Athlete blueprint': 'Plano del atleta',
      'Athletics Leaderboard': 'Clasificación de atletismo',
      'Athletics Watchlist': 'Lista de seguimiento de atletismo',
      'Automatically recalculated from your saved activities and current filters.':
          'Recalculado automáticamente a partir de tus actividades guardadas y los filtros actuales.',
      'Autopilot cues': 'Indicaciones del piloto automático',
      'Avg readiness': 'Preparación media',
      'BACK': 'ATRÁS',
      'BENEFITS & PHYSIOLOGY': 'BENEFICIOS & FISIOLOGÍA',
      'BIOENERGETICS MAP': 'MAPA BIOENERGÉTICO',
      'Barcode not found': 'Código de barras no encontrado',
      'Behavior goals': 'Objetivos de conducta',
      'Benchmark gaps': 'Brechas frente al benchmark',
      'Block momentum': 'Impulso del bloque',
      'Block narrative': 'Narrativa del bloque',
      'Block roadmap': 'Hoja de ruta del bloque',
      'Build your equipment locker': 'Monta tu taquilla de equipamiento',
      'Built in RUNCYRA': 'Creado en RUNCYRA',
      'By accessing or using RUNCYRA ("the App"), you agree to be bound by these Terms of Service. If you do not agree to these terms, please do not use the App.':
          'Al acceder a RUNCYRA («la App») o usarla, aceptas quedar vinculado por estos Términos del servicio. Si no aceptas estos términos, no uses la App.',
      'SHOW 3D': 'MOSTRAR 3D',
      'HIDE 3D': 'OCULTAR 3D',
      'AVERAGE PACE': 'RITMO MEDIO',
      'WATCH THE WALL': 'CUIDADO CON EL MURO',
      'STABLE FUEL': 'COMBUSTIBLE ESTABLE',
      'Calories burned': 'Calorías quemadas',
      'Carbohydrates': 'Carbohidratos',
      'Hourly expenditure': 'Gasto por hora',
      'Fluid loss': 'Pérdida de líquidos',
      'Swipe finger across the graph to inspect route kilometers':
          'Desliza el dedo por el gráfico para inspeccionar los kilómetros de la ruta',
      'CHALLENGES': 'RETOS',
      'CLAIM REWARD': 'RECLAMAR RECOMPENSA',
      'COACH NOTES': 'NOTAS DEL ENTRENADOR',
      'Camera': 'Cámara',
      'Change route': 'Cambiar ruta',
      'Changes to Terms': 'Cambios en los términos',
      'Changes to This Policy': 'Cambios en esta política',
      'Checklist': 'Lista de comprobación',
      'Choose Photo Source': 'Elige la fuente de la foto',
      'Clear filters': 'Borrar filtros',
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
      'Coach signal': 'Señal del entrenador',
      'Coach snapshot': 'Resumen del entrenador',
      'Coach transparency': 'Transparencia del entrenador',
      'Coach trust summary': 'Resumen de confianza en el entrenador',
      'Coach week': 'Semana del coach',
      'Coach week outlook': 'Perspectiva semanal del entrenador',
      'Complete rest. Keep the day psychologically easy too.':
          'Descanso total. Mantén el día ligero también a nivel psicológico.',
      'Compliance forecast': 'Previsión de cumplimiento',
      'Confidence': 'Confianza',
      'Confidence pulse': 'Pulso de confianza',
      'Connect heart rate, pace, or power streams to unlock this view.':
          'Conecta los flujos de frecuencia cardíaca, ritmo o potencia para desbloquear esta vista.',
      'Connected data': 'Datos conectados',
      'Consistency economics': 'Economía de la constancia',
      'Consistency rescue': 'Rescate de la constancia',
      'Contact Us': 'Contáctanos',
      'Control tower': 'Torre de control',
      'Cost of aggression': 'Coste de la agresividad',
      'Create a new ladder and start tracking what unlocks each next tier.':
          'Crea una nueva escalera y empieza a seguir qué desbloquea cada nivel siguiente.',
      'Current tier progress': 'Progreso del nivel actual',
      'Cycle Command Center': 'Centro de mando del ciclo',
      'Cycle structure': 'Estructura del ciclo',
      'DECISION SUPPORT ENGINE': 'MOTOR DE APOYO A LA DECISIÓN',
      'DEMO': 'DEMO',
      'Daily Recovery Cockpit': 'Panel diario de recuperación',
      'Daily and weekly challenges should feel like a live mission board, not a passive checklist. This is where return pressure stays visible between meets.':
          'Los retos diarios y semanales deben sentirse como un tablero de misiones vivo, no como una lista pasiva. Aquí es donde la presión por volver sigue visible entre competiciones.',
      'Daily coach call': 'Decisión diaria del entrenador',
      'Data Storage and Security': 'Almacenamiento y seguridad de datos',
      'Data and Accuracy': 'Datos y precisión',
      'Data quality audit': 'Auditoría de calidad de datos',
      'Date': 'Fecha',
      'Day Planner': 'Planificador del día',
      'Day mission': 'Misión del día',
      'Decision debt': 'Deuda de decisiones',
      'Decision windows': 'Ventanas de decisión',
      'Default': 'Predeterminado',
      'Delete Record': 'Eliminar registro',
      'Description': 'Descripción',
      'Description of Service': 'Descripción del servicio',
      'Discard': 'Descartar',
      'Disciplines': 'Disciplinas',
      'Distribution': 'Distribución',
      'Durability watch': 'Vigilancia de durabilidad',
      'ELITE TIMING ARCHITECTURE': 'ARQUITECTURA DE TIMING DE ÉLITE',
      'ENTER RACE': 'ENTRAR EN LA CARRERA',
      'EVENT SCHEDULE': 'PROGRAMA DE COMPETICIÓN',
      'EXPORT TO REELS / STORIES': 'EXPORTAR A REELS / STORIES',
      'Each card should answer one question fast: is this venue worth another check, and why now?':
          'Cada tarjeta debe responder rápido a una sola pregunta: ¿merece la pena volver a mirar este lugar, y por qué ahora?',
      'Each phase has a job, and most wasted weeks come from drifting away from that job without noticing.':
          'Cada fase tiene una función, y la mayoría de las semanas desperdiciadas vienen de alejarte de ella sin darte cuenta.',
      'Edit Name': 'Editar nombre',
      'Educational content only. For medical conditions, eating disorders, or persistent symptoms (fatigue, injuries, GI issues), involve a qualified clinician or sports dietitian.':
          'Contenido solo educativo. Ante enfermedades, trastornos alimentarios o síntomas persistentes (fatiga, lesiones, problemas digestivos), consulta a un profesional sanitario o a un dietista deportivo cualificado.',
      'Elevation': 'Desnivel',
      'Elevation Profile': 'Perfil de elevación',
      'Evening': 'Noche',
      'Event proximity pressure': 'Presión por la cercanía de la competición',
      'Execution checkpoints': 'Puntos de control de ejecución',
      'Execution robustness': 'Robustez de la ejecución',
      'Execution simplicity': 'Simplicidad de ejecución',
      'Export the current coach horizon to calendar to unlock execution scoring, post-workout reviews, and debrief quality.':
          'Exporta el horizonte actual del entrenador al calendario para desbloquear la puntuación de ejecución, las revisiones post-entrenamiento y la calidad del debrief.',
      'Failure mode radar': 'Radar de modos de fallo',
      'Fallback options': 'Opciones alternativas',
      'Fantasy board is full. Remove one ticket before adding another.':
          'El tablero de fantasy está lleno. Quita un ticket antes de añadir otro.',
      'Fetching nutrition data...': 'Obteniendo datos de nutrición...',
      'Focus ladder': 'Escalera de foco',
      'Forge mission': 'Forjar misión',
      'Freshness budget': 'Presupuesto de frescura',
      'Freshness is a resource. The coach should show where it needs to be protected and where it is most likely to leak away.':
          'La frescura es un recurso. El entrenador debe mostrar dónde protegerla y por dónde es más probable que se escape.',
      'Friction map': 'Mapa de fricción',
      'Fueling intervention': 'Intervención en la alimentación',
      'Functional Age': 'Edad funcional',
      'GAMEDAY PROTOCOL': 'PROTOCOLO DEL DÍA DE COMPETICIÓN',
      'Gallery': 'Galería',
      'Gear': 'Equipo',
      'Goal pressure alignment': 'Alineación de la presión del objetivo',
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
      'If the day does not feel the way the plan expected, these are the next safest decisions.':
          'Si el día no va como el plan esperaba, estas son las decisiones más seguras a continuación.',
      'If you have any questions about these Terms of Service, please contact us through the app or email us at support@runcyra.com.':
          'Si tienes alguna pregunta sobre estos Términos de Servicio, contáctanos a través de la app o escríbenos a support@runcyra.com.',
      'If you have any questions about this Privacy Policy, please contact us through the app or email us at support@runcyra.com.':
          'Si tienes alguna pregunta sobre esta Política de privacidad, contáctanos a través de la app o escríbenos a support@runcyra.com.',
      'If-then rules': 'Reglas si-entonces',
      'Illness flag': 'Marca de enfermedad',
      'Import Activities': 'Importar actividades',
      'Improve': 'Mejorar',
      'Information We Collect': 'Información que recopilamos',
      'Injury-sensitive mode': 'Modo sensible a lesiones',
      'Intellectual Property': 'Propiedad intelectual',
      'Intensity distribution': 'Distribución de la intensidad',
      'Intensity ladder': 'Escalera de intensidad',
      'Introduction': 'Introducción',
      'Key Concepts': 'Conceptos clave',
      'Key session map': 'Mapa de sesiones clave',
      'LANE': 'CALLE',
      'Lanes & Signals': 'Calles & señales',
      'Last updated: April 2026': 'Última actualización: abril de 2026',
      'Launch': 'Iniciar',
      'Level A Supplement Library': 'Biblioteca de suplementos de nivel A',
      'Limitation of Liability': 'Limitación de responsabilidad',
      'Load distribution': 'Distribución de la carga',
      'Load honesty': 'Honestidad de la carga',
      'Log': 'Registrar',
      'Log Activity': 'Registrar actividad',
      'Log what actually happened so the coach can judge execution quality and adapt the next week more intelligently.':
          'Registra lo que realmente pasó para que el entrenador pueda juzgar la calidad de la ejecución y ajustar la próxima semana con más criterio.',
      'Main contributors': 'Factores principales',
      'Manual': 'Manual',
      'Map Conquest': 'Conquista del mapa',
      'Map conquest contribution': 'Contribución a la conquista del mapa',
      'Meet Calendar': 'Calendario de competiciones',
      'Meet Radar': 'Radar de Competiciones',
      'Meet Radar turns raw leaderboard rows into a quick venue briefing so the athletics tab feels alive, recent, and worth reopening.':
          'Meet Radar convierte las filas en bruto de la clasificación en un briefing rápido de la sede, para que la pestaña de atletismo se sienta viva, reciente y digna de volver a abrir.',
      'Micro-cycle verdict': 'Veredicto del microciclo',
      'Micronutrient Optimization': 'Optimización de micronutrientes',
      'Minimum effective week': 'Semana mínima efectiva',
      'Minutes': 'Minutos',
      'Mission Pressure': 'Presión de la misión',
      'Morning': 'Mañana',
      'Next best actions': 'Siguientes mejores acciones',
      'Next move': 'Próximo paso',
      'No activities yet.': 'Todavía no hay actividades.',
      'No activity stream available yet':
          'Aún no hay flujo de actividad disponible',
      'No equipment': 'Sin equipamiento',
      'No fantasy tickets drafted yet. Start with one leader and one watchlist-backed athlete so the board has both safety and tension.':
          'Aún no has creado ningún ticket de fantasy. Empieza con un líder y un atleta de tu lista de seguimiento para que el panel tenga seguridad y tensión.',
      'No hard work planned today. Keep movement easy and let recovery do the real work.':
          'Hoy no hay trabajo duro en el plan. Mantén el movimiento suave y deja que la recuperación haga el trabajo de verdad.',
      'No meets matching filters found.':
          'No se encontraron competiciones que coincidan con los filtros.',
      'No route found in the imported file':
          'No se encontró ninguna ruta en el archivo importado',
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
      'Glucose & Glycemic Response': 'Glucosa y respuesta glucémica',
      'Nutrition saved and added to Library!':
          '¡Nutrición guardada y añadida a la Biblioteca!',
      'Obnovit': 'Actualizar',
      'Open Event Hub': 'Abrir el centro de eventos',
      'Open athlete': 'Abrir atleta',
      'Open athletics': 'Abrir atletismo',
      'Open challenge forge': 'Abrir la forja de desafíos',
      'Open creator mode': 'Abrir el modo creador',
      'Open full readout': 'Abrir el informe completo',
      'Open game': 'Abrir juego',
      'Open module': 'Abrir módulo',
      'Open share cards': 'Abrir las tarjetas para compartir',
      'Open training': 'Abrir entrenamiento',
      'Outdoor': 'Aire libre',
      'Outdoor sessions should visibly move the season map, not disappear after upload.':
          'Las sesiones al aire libre deberían mover visiblemente el mapa de temporada, no desaparecer tras subirlas.',
      'Overlay Studio': 'Estudio de overlays',
      'PERFORMANCE FOCUS': 'ENFOQUE DE RENDIMIENTO',
      'PERFORMANCE NUTRITION EDUCATION': 'FORMACIÓN EN NUTRICIÓN DEPORTIVA',
      'PHASE GOAL': 'OBJETIVO DE FASE',
      'Pain flag': 'Marcador de dolor',
      'Performance Card': 'Tarjeta de rendimiento',
      'Performance Chart': 'Gráfico de Rendimiento',
      'Performance Ladder': 'Escalera de rendimiento',
      'Periodization Module': 'Módulo de periodización',
      'Personal Records': 'Récords personales',
      'Phase exit criteria': 'Criterios de salida de la fase',
      'Phase fit': 'Ajuste a la fase',
      'Phase guardrails': 'Límites de la fase',
      'Plan stability': 'Estabilidad del plan',
      'Post-session readout': 'Lectura posterior a la sesión',
      'Priority race': 'Carrera prioritaria',
      'Priority stack': 'Pila de prioridades',
      'Pro coach roadmap': 'Hoja de ruta del coach Pro',
      'Progress': 'Progreso',
      'Progress snapshot': 'Instantánea del progreso',
      'Progression timeline': 'Cronología de progresión',
      'Quick symptom logging': 'Registro rápido de síntomas',
      'Quick take': 'Resumen rápido',
      'Quick-add amount updated in Library.':
          'Cantidad de añadido rápido actualizada en la Biblioteca.',
      'READINESS': 'PREPARACIÓN',
      'RECOMMENDED WORKOUTS': 'ENTRENAMIENTOS RECOMENDADOS',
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
      'Readiness Breakdown': 'Desglose de la preparación',
      'Readiness check-in': 'Check-in de preparación',
      'Readiness decay risk': 'Riesgo de caída de la preparación',
      'Readiness windows': 'Ventanas de preparación',
      'Recipe ingredients': 'Ingredientes de la receta',
      'Recommended Stacks': 'Stacks Recomendados',
      'Recovery Alerts': 'Alertas de recuperación',
      'Recovery confidence': 'Confianza en la recuperación',
      'Recovery contour': 'Contorno de recuperación',
      'Recovery ladder': 'Escalera de recuperación',
      'Recovery protocol': 'Protocolo de recuperación',
      'Rekordy': 'Récords',
      'Remove route': 'Eliminar ruta',
      'Replan confidence': 'Confianza en la replanificación',
      'Replan watch': 'Vigilancia de replanificación',
      'Resource allocation': 'Asignación de recursos',
      'Rest or very light movement. Keep the day clean and let freshness come back.':
          'Descanso o movimiento muy suave. Mantén el día limpio y deja que vuelva la frescura.',
      'Retry': 'Reintentar',
      'Risk alerts': 'Alertas de riesgo',
      'Rival Pressure': 'Presión de los rivales',
      'Route imported successfully': 'Ruta importada correctamente',
      'Route overlay': 'Superposición de la ruta',
      'SELECT DISCIPLINE': 'ELIGE DISCIPLINA',
      'START LIST': 'LISTA DE SALIDA',
      'Satellite': 'Satélite',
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
      'Scan Food Barcode': 'Escanear código de barras del alimento',
      'Season Journey': 'Viaje de temporada',
      'Season context': 'Contexto de temporada',
      'Season roadmap': 'Hoja de ruta de la temporada',
      'Select Duration': 'Selecciona la duración',
      'Select activities to import': 'Selecciona las actividades a importar',
      'Selected splits': 'Parciales seleccionados',
      'Serving Definition': 'Definición de Ración',
      'Session cost map': 'Mapa de coste de las sesiones',
      'Share a clean spotlight card so athletics feels like a story worth passing on, not only browsing.':
          'Comparte una tarjeta destacada limpia para que el atletismo se sienta como una historia digna de compartir, no solo de ojear.',
      'Shareable athlete cards': 'Tarjetas de atleta compartibles',
      'Short signals worth your attention before you compare longer trends.':
          'Señales cortas que merecen tu atención antes de comparar tendencias más largas.',
      'Signal blind spots': 'Puntos ciegos de la señal',
      'Signals to carry forward': 'Señales que llevarte contigo',
      'Sledovat reklamu (+3 starty)': 'Ver anuncio (+3 salidas)',
      'Sleep Need': 'Necesidad de sueño',
      'Sleep Timing Coach': 'Coach de horarios de sueño',
      'Social Hub': 'Centro social',
      'Sources': 'Fuentes',
      'Split cues': 'Avisos de parciales',
      'Splits': 'Parciales',
      'Stimulus coverage': 'Cobertura de estímulos',
      'Strain Target': 'Objetivo de esfuerzo',
      'Strategic patience': 'Paciencia estratégica',
      'Streaks with meaning': 'Rachas con sentido',
      'Stress balance': 'Balance de carga',
      'Strict low-fiber, high carb sequence (10g/kg BW) to saturate muscle glycogen stores.':
          'Secuencia estricta baja en fibra y alta en carbohidratos (10g/kg BW) para saturar los depósitos de glucógeno muscular.',
      'Success markers': 'Indicadores de éxito',
      'Support bottleneck': 'Cuello de botella del soporte',
      'Support pressure': 'Presión del apoyo',
      'TRAINING': 'ENTRENAMIENTO',
      'TRAINING STORY': 'HISTORIA DEL ENTRENAMIENTO',
      'Tap a module for a practical deep dive (key concepts, numbers to remember, and action steps).':
          'Toca un módulo para un análisis práctico a fondo (conceptos clave, cifras que recordar y pasos a seguir).',
      'Tap the chart to inspect each point.':
          'Toca el gráfico para inspeccionar cada punto.',
      'Taper shield': 'Escudo del tapering',
      'Target goals updated!': '¡Objetivos actualizados!',
      'Termination': 'Terminación',
      'Terrain': 'Terreno',
      'The App and its original content, features, and functionality are owned by RUNCYRA and are protected by international copyright, trademark, and other intellectual property laws. You retain ownership of any data you submit to the App.':
          'La App y su contenido original, sus funciones y su funcionalidad son propiedad de RUNCYRA y están protegidos por las leyes internacionales de derechos de autor, marcas y otras leyes de propiedad intelectual. Conservas la propiedad de cualquier dato que envíes a la App.',
      'The App may integrate with third-party services like Strava. Your use of these services is subject to their respective terms and privacy policies. We are not responsible for the content, practices, or availability of any third-party services.':
          'La App puede integrarse con servicios de terceros como Strava. Tu uso de esos servicios está sujeto a sus respectivos términos y políticas de privacidad. No nos hacemos responsables del contenido, las prácticas ni la disponibilidad de ningún servicio de terceros.',
      'The biggest drivers versus the previous meaningful synced day.':
          'Los mayores factores frente al último día sincronizado con datos relevantes.',
      'The coach should make it obvious what matters most right now instead of treating every recommendation as equally urgent.':
          'El entrenador debe dejar claro qué es lo más importante ahora mismo, en lugar de tratar cada recomendación como igual de urgente.',
      'The coach should show what it knows, what it is inferring, and what would make the decision sharper.':
          'El entrenador debería mostrar qué sabe, qué está infiriendo y qué haría más precisa la decisión.',
      'The dashboard is connected, but it still needs a few usable Apple Health samples before today can be scored well.':
          'El panel está conectado, pero aún necesita algunas muestras utilizables de Apple Health para poder puntuar bien el día de hoy.',
      'The point of this board is not generic sharing. It gives the athlete a short list of outputs that already have narrative tension, useful proof, and a next move.':
          'El sentido de este tablero no es compartir por compartir. Le da al atleta una lista corta de resultados que ya tienen tensión narrativa, pruebas útiles y un siguiente paso.',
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
      'These rules make the coach easier to use under pressure, because the response is already decided before the moment gets noisy.':
          'Estas reglas hacen que el entrenador sea más fácil de usar bajo presión, porque la respuesta ya está decidida antes de que el momento se vuelva ruidoso.',
      'Third-Party Integrations': 'Integraciones de terceros',
      'Third-Party Services': 'Servicios de terceros',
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
      'This ring is meant to make the trend readable in one glance first, then explain the number on tap.':
          'Este anillo está pensado para que la tendencia se lea de un vistazo y para explicar el número al tocarlo.',
      'This will permanently delete this training session.':
          'Esto eliminará permanentemente esta sesión de entrenamiento.',
      'To the maximum extent permitted by law, RUNCYRA shall not be liable for any indirect, incidental, special, consequential, or punitive damages, or any loss of profits or revenues, or loss of data arising out of your use or inability to use the App.':
          'En la máxima medida permitida por la ley, RUNCYRA no será responsable de daños indirectos, incidentales, especiales, consecuentes o punitivos, ni de la pérdida de beneficios o ingresos, ni de la pérdida de datos derivada del uso o de la imposibilidad de usar la App.',
      'Tomorrow preview': 'Vista previa de mañana',
      'Total': 'Total',
      'Training Calendar': 'Calendario de entrenamiento',
      'Training identity': 'Identidad de entrenamiento',
      'Training load is high (>75%). Risk of injury elevated. Consider a Recovery session.':
          'La carga de entrenamiento es alta (>75%). Riesgo de lesión elevado. Considera una sesión de recuperación.',
      'Traveling to start': 'En camino a la salida',
      'Body hotspots': 'Puntos del cuerpo',
      'High volume': 'Alto volumen',
      'Standard workout': 'Entrenamiento estándar',
      'Rest day': 'Día de descanso',
      'Enter a number greater than 0 for {field}{unit}.':
          'Introduce un número mayor que 0 para {field}{unit}.',
      'Enter a value between 0 and {max} for {field}{unit}.':
          'Introduce un valor entre 0 y {max} para {field}{unit}.',
      'Enter 0 or a positive number for {field}{unit}.':
          'Introduce 0 o un número positivo para {field}{unit}.',
      'Enter a whole number between {min} and {max} for {field}{unit}.':
          'Introduce un número entero entre {min} y {max} para {field}{unit}.',
      'Enter pace as mm:ss between 1:00 and 10:00.':
          'Introduce el ritmo como mm:ss entre 1:00 y 10:00.',
      'Enter a valid time greater than 0 (e.g. 10.45 or 4:18.20) in {unit}.':
          'Introduce un tiempo válido mayor que 0 (p. ej. 10.45 o 4:18.20) en {unit}.',
      'Enter a valid number greater than 0 (e.g. 7.85) in {unit}.':
          'Introduce un número válido mayor que 0 (p. ej. 7.85) en {unit}.',
      'Max heart rate must be greater than or equal to average heart rate.':
          'La frecuencia cardíaca máxima debe ser mayor o igual que la media.',
      'Race result': 'Resultado de la carrera',
      'Exporting bio-aura': 'Exportando bio-aura',
      'Trend': 'Tendencia',
      'Try again': 'Inténtalo de nuevo',
      'Use this for cold, fever, systemic symptoms, or feeling clearly unwell.':
          'Úsalo si tienes resfriado, fiebre, síntomas sistémicos o te sientes claramente mal.',
      'Use this when there is a mechanical issue, not just normal fatigue.':
          'Usa esto cuando haya un problema mecánico, no solo fatiga normal.',
      'User Accounts': 'Cuentas de usuario',
      'VO2MAX ESTIMATE': 'ESTIMACIÓN DE VO2MAX',
      'VO2 Max Estimate': 'Estimación de VO2 Max',
      'Heart Rate Zones': 'Zonas de frecuencia cardíaca',
      'Pace Zones': 'Zonas de ritmo',
      'Power Zones': 'Zonas de potencia',
      'Speed Zones': 'Zonas de velocidad',
      'Running Power Zones': 'Zonas de potencia de carrera',
      'Cycling Power Zones': 'Zonas de potencia de ciclismo',
      'View all': 'Ver todo',
      'WIND-AIDED': 'CON VIENTO A FAVOR',
      'Waiting for enough synced data':
          'Esperando suficientes datos sincronizados',
      'Waiting for signal': 'Esperando señal',
      'We may integrate with third-party services like Strava. These services have their own privacy policies, and we encourage you to review them. We are not responsible for the privacy practices of any third-party services.':
          'Es posible que nos integremos con servicios de terceros como Strava. Estos servicios tienen sus propias políticas de privacidad y te recomendamos que las revises. No somos responsables de las prácticas de privacidad de ningún servicio de terceros.',
      'We may terminate or suspend your access to the App immediately, without prior notice, for any reason, including breach of these Terms. Upon termination, your right to use the App will cease.':
          'Podemos cancelar o suspender tu acceso a la App de inmediato, sin aviso previo y por cualquier motivo, incluido el incumplimiento de estos Términos. Al cancelarse, tu derecho a usar la App queda extinguido.',
      'We may update this Privacy Policy from time to time. We will notify you of any changes by posting the new policy in the app and updating the "Last updated" date.':
          'Podemos actualizar esta Política de Privacidad de vez en cuando. Te notificaremos cualquier cambio publicando la nueva política en la app y actualizando la fecha "Última actualización".',
      'We reserve the right to modify these Terms at any time. We will notify you of significant changes by posting the updated terms in the App. Your continued use of the App after such modifications constitutes your acceptance of the modified terms.':
          'Nos reservamos el derecho a modificar estos Términos en cualquier momento. Te informaremos de los cambios importantes publicando los términos actualizados en la App. Si sigues usando la App tras esas modificaciones, aceptas los términos modificados.',
      'Week volatility': 'Volatilidad de la semana',
      'Weekly Review': 'Revisión semanal',
      'Weekly architecture': 'Arquitectura de la semana',
      'Weekly strategy memo': 'Memo estratégico semanal',
      'What To Do Today': 'Qué hacer hoy',
      'What it means now': 'Qué significa ahora',
      'What the effort means': 'Qué significa el esfuerzo',
      'What to do': 'Qué hacer',
      'What to log next': 'Qué registrar a continuación',
      'What today should look like, and how the next 6 days are likely to evolve if you follow the coach cleanly.':
          'Cómo debería ser el día de hoy y cómo evolucionarán probablemente los próximos 6 días si sigues al entrenador sin desviarte.',
      'Why The Score Moved': 'Por Qué Se Movió La Puntuación',
      'Workout analysis': 'Análisis del entrenamiento',
      'YOU': 'TÚ',
      'Your Rights': 'Tus derechos',
      'Zone snapshot': 'Resumen de la zona',
      'entries': 'entradas',
      'profile level': 'nivel de perfil',
      'session slots': 'espacios de sesión',
      'tier': 'nivel',
      '⚡ FIRED UP': '⚡ A TOPE',
      '🔥 HOT': '🔥 AL ROJO',
      'Pin': 'Fijar',
      'Unpin': 'Quitar',
      'Cycle focus discipline': 'Cambiar disciplina principal',
      'Previous workout': 'Entrenamiento anterior',
      'Next workout': 'Siguiente entrenamiento',
      'Decrease hours': 'Reducir horas',
      'Increase hours': 'Aumentar horas',
      'Decrease minutes': 'Reducir minutos',
      'Increase minutes': 'Aumentar minutos',
      // Second localisation wave.
      '(YOU)': '(TÚ)',
      '+100 GET': '+100 GET',
      '100% feature engagement! All registered features have active usage logs.':
          '¡100% de uso de funciones! Todas las funciones registradas tienen registros de uso activos.',
      '19:35 min (3:55/km)': '19:35 min (3:55/km)',
      '9:16 Story Studio': '9:16 Story Studio',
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
      'ACHIEVEMENTS': 'LOGROS',
      'ACTIVE': 'ACTIVO',
      'AI Shadow Duel': 'Duelo contra la sombra de la IA',
      'AKCE': 'ACCIONES',
      'ANALYTICS & PRODUCT HEALTH': 'ANALÍTICA & SALUD DEL PRODUCTO',
      'Academy lesson marked as mastered.':
          'Lección de la academia marcada como dominada.',
      'Academy progress should stay tied to real-world evidence instead of drifting into theory.':
          'El progreso en la academia debe seguir anclado a evidencia real en lugar de derivar hacia la teoría.',
      'Accent Color': 'Color de acento',
      'Accountability Coach': 'Coach de compromiso',
      'Active protocol cleared.': 'Protocolo activo borrado.',
      'Adaptive Alerts': 'Alertas adaptativas',
      'Adaptive Setup': 'Configuración adaptativa',
      'Add': 'Añadir',
      'Add ingredients with an exact amount so this can be logged fast later.':
          'Añade los ingredientes con una cantidad exacta para poder registrarlo rápido después.',
      'Alert Routing': 'Enrutamiento de alertas',
      'All types': 'Todos los tipos',
      'Athlete Card': 'Ficha del atleta',
      'Athlete Profile': 'Perfil del atleta',
      'Athlete card sharing was dismissed.':
          'Se ha cancelado el envío de la tarjeta del atleta.',
      'Away for ': 'Ausente durante ',
      'BACKGROUND SYNC QUEUE MONITOR':
          'MONITOR DE LA COLA DE SINCRONIZACIÓN EN SEGUNDO PLANO',
      'BPM': 'BPM',
      'Build meals that are actually good.':
          'Crea comidas que de verdad merezcan la pena.',
      'Build your own operating system':
          'Construye tu propio sistema operativo',
      'CALCULATED COMPARISON': 'COMPARACIÓN CALCULADA',
      'CGM disconnected': 'CGM desconectado',
      'CLOSE': 'CERRAR',
      'CNS: ': 'SNC: ',
      'COACH': 'ENTRENADOR',
      'COACH ANALYSIS': 'ANÁLISIS DEL ENTRENADOR',
      'COACH FEEDBACK': 'FEEDBACK DEL ENTRENADOR',
      'COMPETITION TYPE': 'TIPO DE COMPETICIÓN',
      'COPY & SHARE': 'COPIAR Y COMPARTIR',
      'CORE SYSTEM CONNECTIVITY': 'CONECTIVIDAD DEL SISTEMA CENTRAL',
      'CRIT': 'CRIT',
      'CYBER DECK: SYSTEM HEALTH': 'CYBER DECK: ESTADO DEL SISTEMA',
      'Cena': 'Precio',
      'Cena kompletu': 'Precio del conjunto',
      'Challenge Control Center': 'Centro de control de retos',
      'Challenges that steer behaviour, not just celebrate it.':
          'Retos que dirigen el comportamiento, no que solo lo celebran.',
      'Choose a sensor path. This app uses CGM as a trust multiplier for meal decoding, not just as another raw graph.':
          'Elige una vía de sensor. Esta app usa el CGM como multiplicador de confianza al descodificar las comidas, no como otro gráfico en bruto.',
      'Choose the right alert force, not just the right alert topic.':
          'Elige la intensidad correcta de la alerta, no solo el tema correcto.',
      'Clear': 'Borrar',
      'Moderate': 'Moderada',
      'no data': 'sin datos',
      'Your cells excelled this week! Mitochondrial respiration ran at full capacity and Zone 2 lipid oxidation dominated as your energy substrate, building a rock-solid endurance base.':
          '¡Tus células brillaron esta semana! La respiración mitocondrial y la zona 2 construyeron una base sólida.',
      'A week of pure fire! Muscle oxygenation SmO2 dipped into anaerobic depletion during intervals, building raw muscular power and lactate tolerance.':
          '¡Semana de fuego! La oxigenación muscular bajó en intervalos, mejorando potencia y tolerancia al lactato.',
      'Masterful balance and deep recovery. Focused coherent HRV breathing and active recovery kept your HPA stress axis balanced and your nervous system calm.':
          'Equilibrio magistral y recuperación profunda. La respiración coherente mantuvo tu sistema nervioso en calma.',
      'Total command over clan territories! You captured 14 new city districts, won AR geolocation battles, and scored record guild points.':
          '¡Dominio total de los territorios! Capturaste 14 distritos nuevos y sumaste puntos récord para el gremio.',
      'Weekly Bio-Aura': 'Bio-aura semanal',
      'Generate a visual summary of your weekly physiological identity. Your glowing plasma bio-aura is built to stand out on social feeds.':
          'Genera un resumen visual de tu identidad fisiológica semanal. Tu bio-aura de plasma destacará en redes sociales.',
      'EXPORTING BIO-AURA: {percent}%': 'EXPORTANDO BIO-AURA: {percent}%',
      'Aura saved for Instagram!': '¡Aura guardada para Instagram!',
      'PULSING PLASMA AURA (WRAPPED STYLE)':
          'AURA DE PLASMA PULSANTE (ESTILO WRAPPED)',
      'WEEKLY PHYSIOLOGICAL IDENTITY:': 'IDENTIDAD FISIOLÓGICA SEMANAL:',
      'BEAST': 'BESTIA',
      'STORM': 'TORMENTA',
      'FLOW': 'FLUJO',
      'SOVEREIGN': 'SOBERANO',
      'WEEKLY AURA SUMMARY': 'RESUMEN SEMANAL DEL AURA',
      'PLASMA PULSE SPEED': 'VELOCIDAD DE PULSO DE PLASMA',
      'AURA GLOW INTENSITY': 'INTENSIDAD DEL BRILLO',
      'VIRAL WATERMARK & REFERRAL QR': 'MARCA DE AGUA Y QR',
      'SHARE BIO-AURA TO INSTAGRAM STORIES': 'COMPARTIR BIO-AURA EN INSTAGRAM',
      'Thanks for sharing on social feeds. Your cells received an energy boost!':
          '¡Gracias por compartir! Tus células recibieron un impulso de energía.',
      'CLOSE MATRIX': 'CERRAR MATRIZ',
      'Enter a whole number between 101 and 249 bpm.':
          'Introduce un número entero entre 101 y 249 lpm.',
      'Enter a whole number between 31 and 119 bpm.':
          'Introduce un número entero entre 31 y 119 lpm.',
      'Resting HR must be lower than Max HR.':
          'La frecuencia en reposo debe ser menor que la máxima.',
      'Enter a whole number between 40 and 400 mg/dL.':
          'Introduce un número entero entre 40 y 400 mg/dL.',
      'Enter a positive amount between 0.1 and 10000 {unit}.':
          'Introduce una cantidad positiva entre 0,1 y 10000 {unit}.',
      'Enter a recipe name (e.g., Post-run smoothie).':
          'Introduce un nombre de receta (p. ej., Batido post-entreno).',
      'Add at least one ingredient before saving.':
          'Añade al menos un ingrediente antes de guardar.',
      'Enter a model name (e.g., Vaporfly 3).':
          'Introduce un nombre de modelo (p. ej., Vaporfly 3).',
      'Expand sheet': 'Expandir panel',
      'Collapse sheet': 'Contraer panel',
      'Close sheet': 'Cerrar panel',
      'Active Recovery': 'Recuperación activa',
      'HEEL': 'TALÓN',
      'Interval phase progress': 'Progreso de la fase del intervalo',
      'month': 'mes',
      'Runner started workout (waiting to exit privacy zone)...':
          'El corredor inició el entrenamiento (esperando salir de la zona privada)...',
      'Privacy protection active': 'Protección de privacidad activa',
      '{label} sent!': '¡{label} enviado!',
      'Live tracking actions': 'Acciones de seguimiento en vivo',
      'ideal': 'ideal',
      'Compare with another workout': 'Comparar con otro entrenamiento',
      'You need at least one other workout in your log to compare.':
          'Necesitas al menos otro entrenamiento para comparar.',
      'The closest matching workouts are sorted at the top.':
          'Los entrenamientos más similares aparecen arriba.',
      'Overlay save was cancelled.':
          'Se canceló el guardado de la superposición.',
      'Overlay sharing was cancelled.':
          'Se canceló compartir la superposición.',
      'Overlay sharing failed: {error}':
          'Error al compartir la superposición: {error}',
      'Overlay is not ready yet.': 'La superposición aún no está lista.',
      'Failed to render PNG.': 'No se pudo generar el PNG.',
      'Overlay saved to Photos.': 'Superposición guardada en Fotos.',
      'Overlay saved to {path}': 'Superposición guardada en {path}',
      'Download a PNG for the whole activity, route map, or a combined overlay with selected splits.':
          'Descarga un PNG de la actividad, el mapa o una superposición con los parciales elegidos.',
      'Light text': 'Texto claro',
      'White': 'Blanco',
      'Black': 'Negro',
      'Font size': 'Tamaño de fuente',
      'Column count': 'Número de columnas',
      'Clean route overlay for sharing':
          'Superposición limpia de ruta para compartir',
      'Turn the activity into a shareable story card for Instagram, WhatsApp, or camera roll.':
          'Convierte la actividad en una tarjeta compartible para Instagram, WhatsApp o tu galería.',
      'Highly demanding endurance stimulus':
          'Estímulo de resistencia muy exigente',
      'Optimal aerobic capacity development':
          'Desarrollo óptimo de la capacidad aeróbica',
      'Aerobic base maintenance': 'Mantenimiento de la base aeróbica',
      'COMPLETED DISTANCE': 'DISTANCIA COMPLETADA',
      'Moving time: {time}': 'Tiempo en movimiento: {time}',
      'Total: {time}': 'Total: {time}',
      'Best: {pace}': 'Mejor: {pace}',
      'Even pace': 'Ritmo uniforme',
      'Effort: {rpe}/10': 'Esfuerzo: {rpe}/10',
      'Elevation gain': 'Desnivel positivo',
      'POWER': 'POTENCIA',
      'CADENCE & LOAD': 'CADENCIA Y CARGA',
      'Cardiovascular load': 'Carga cardiovascular',
      'Recommended recovery: {hours} hours':
          'Recuperación recomendada: {hours} horas',
      'BIOMECHANICS & GAIT ANALYSIS': 'BIOMECÁNICA Y ANÁLISIS DE ZANCADA',
      'Biometric breakdown of ground contact time, vertical oscillation, and landing impact pressure based on your run.':
          'Análisis biométrico del tiempo de contacto, oscilación vertical y carga de impacto de tu carrera.',
      'MIDFOOT': 'MEDIOPÍE',
      'FOREFOOT': 'ANTEPIÉ',
      'GROUND CONTACT TIME (GCT)': 'TIEMPO DE CONTACTO (GCT)',
      'VERTICAL OSCILLATION': 'OSCILACIÓN VERTICAL',
      'Center-of-mass bounce height': 'Altura de rebote del centro de masa',
      'FLIGHT RATIO': 'PROPORCIÓN DE VUELO',
      'Flight time vs stance time': 'Tiempo de vuelo frente a apoyo',
      'Limb loading symmetry': 'Simetría de carga entre piernas',
      'COACH BIOMECHANICAL ASSESSMENT': 'EVALUACIÓN BIOMECÁNICA DEL ENTRENADOR',
      'Heel-strike generates a sharp initial impact transient that travels through the knees and hips toward the spine, limiting elastic energy return. Shorten your stride slightly, raise cadence toward 176+ spm, and land closer under your center of mass for a smoother midfoot transition.':
          'El taloneo genera un pico de impacto que sube por rodillas y cadera. Acorta ligeramente la zancada, sube la cadencia hacia 176+ ppm y aterriza bajo tu centro de masa.',
      'Midfoot-strike is biomechanically the most efficient! It markedly lowers braking forces on landing and distributes impact evenly across the calf, Achilles tendon, and arch, maximizing stretch-shortening elastic recoil and conserving energy on longer runs.':
          'El apoyo de mediopié es el más eficiente biomecánicamente: reduce el frenado, reparte mejor el impacto y ahorra energía en tiradas largas.',
      'Forefoot-strike is typical of sprinters and fast runners. It unloads the knees significantly but places high stress on the Achilles tendon and calves. On long runs it can cause early calf fatigue or cramping; maintain ankle mobility and balance load with stretching.':
          'El apoyo de antepié descarga las rodillas pero exige mucho al tendón de Aquiles y gemelos. Mantén buena movilidad de tobillo y estira con regularidad.',
      'Export summary, route, and splits as PNG.':
          'Exportar resumen, ruta y parciales en PNG.',
      'Select at least one split': 'Selecciona al menos un parcial',
      '{selected} of {total} splits in one PNG':
          '{selected} de {total} parciales en un PNG',
      'Select at least one split to export the split overlay.':
          'Selecciona al menos un parcial para exportar la superposición.',
      '{label} · {count} splits': '{label} · {count} parciales',
      'METABOLIC PROFILE & VENTILATION': 'PERFIL METABÓLICO Y VENTILACIÓN',
      'Insufficient data for threshold analysis':
          'Datos insuficientes para el análisis de umbrales',
      'This run does not contain enough continuous heart rate and pace telemetry to reliably estimate virtual VT1/VT2 ventilatory thresholds and substrate oxidation.':
          'Esta carrera no tiene suficiente telemetría continua de pulso y ritmo para estimar VT1/VT2.',
      'Run graded VT1/VT2 metabolic test': 'Realizar prueba metabólica VT1/VT2',
      'Spiroergometry & Substrates': 'Ergometría y sustratos',
      'SUBSTRATE OXIDATION DURING RUN': 'OXIDACIÓN DE SUSTRATOS EN LA CARRERA',
      '{grams} g fat': '{grams} g de grasa',
      'TIME IN VENTILATORY ZONES': 'TIEMPO EN ZONAS VENTILATORIAS',
      'Mixed zone': 'Zona mixta',
      'Glycolytic': 'Glucolítica',
      'Workout text': 'Texto del entrenamiento',
      'Please enter workout text.': 'Introduce el texto del entrenamiento.',
      'Please enter a name.': 'Introduce un nombre.',
      'Please enter a power value.': 'Introduce un valor de potencia.',
      'Please enter a performance value.': 'Introduce un valor de rendimiento.',
      'Please enter plan text.': 'Introduce el texto del plan.',
      'Please enter a plan title.': 'Introduce un título para el plan.',
      'Edit workout title': 'Editar título del entrenamiento',
      'Workout title': 'Título del entrenamiento',
      'Please enter a workout title.':
          'Introduce un título para el entrenamiento.',
      'Build name': 'Nombre de la configuración',
      'Please enter a build name.': 'Introduce un nombre de configuración.',
      'Please enter a route name.': 'Introduce un nombre de ruta.',
      'Pan map': 'Desplazar mapa',
      'Pan north': 'Desplazar al norte',
      'Pan south': 'Desplazar al sur',
      'Pan east': 'Desplazar al este',
      'Pan west': 'Desplazar al oeste',
      'Pan up': 'Desplazar arriba',
      'Pan down': 'Desplazar abajo',
      'Pan left': 'Desplazar a la izquierda',
      'Pan right': 'Desplazar a la derecha',
      'Sticker export': 'Exportar pegatina',
      'Running tools': 'Herramientas de carrera',
      'Strength workout history': 'Historial de fuerza',
      'Log exercise set': 'Registrar serie',
      'Voice coach': 'Entrenador de voz',
      'Add exercise': 'Añadir ejercicio',
      'Day details': 'Detalles del día',
      'Import preview': 'Vista previa de importación',
      'Edit volume goal': 'Editar objetivo de volumen',
      'Workout review': 'Revisión del entrenamiento',
      'Upgrade details': 'Detalles de mejora',
      'Export to watch': 'Exportar al reloj',
      'Edit workout day': 'Editar día de entrenamiento',
      'Overlay studio': 'Estudio de superposición',
      'Achievement details': 'Detalles del logro',
      'Meet details': 'Detalles de la competición',
      'Stats': 'Estadísticas',
      '3D ballistic trajectory': 'Trayectoria balística 3D',
      'Item details': 'Detalles del artículo',
      'Loadout': 'Equipamiento',
      'Rival details': 'Detalles del rival',
      'Build presets': 'Preajustes de configuración',
      'Start blocks': 'Tacos de salida',
      'Athlete connected': 'Atleta conectado',
      'Sport and bike type': 'Tipo de deporte y bici',
      'Route export options': 'Opciones de exportación de ruta',
      'Add food': 'Añadir alimento',
      'Climate hydration plan': 'Plan de hidratación climática',
      'Edit meal': 'Editar comida',
      'Education module': 'Módulo educativo',
      'Add ingredient': 'Añadir ingrediente',
      'Privacy zones': 'Zonas privadas',
      'Shoe rotation': 'Rotación de zapatillas',
      'Streak wager': 'Apuesta de racha',
      'Race predictor algorithm': 'Algoritmo predictor de carrera',
      'Pace and split calculator': 'Calculadora de ritmo y parciales',
      'Import workout': 'Importar entrenamiento',
      'Habit impact journal': 'Diario de impacto de hábitos',
      'Athlete connections': 'Conexiones de atletas',
      'Reel story export': 'Exportar historia de vídeo',
      'Workout share card': 'Tarjeta de entrenamiento',
      'Run finisher share card': 'Tarjeta de carrera finalizada',
      'Territory share card': 'Tarjeta de territorio',
      'Territory command': 'Control de territorio',
      'Quick add distance': 'Añadir distancia rápido',
      'Edit power zones': 'Editar zonas de potencia',
      'Metabolic ramp test': 'Prueba metabólica en rampa',
      'Shoe editor': 'Editor de zapatillas',
      'Close pan controls': 'Cerrar controles de desplazamiento',
      'Inspect territory at center': 'Inspeccionar territorio en el centro',
      'Set privacy zone at map center': 'Fijar zona privada en el centro',
      'Map location': 'Ubicación en el mapa',
      'Destination': 'Destino',
      'Departure time': 'Hora de salida',
      'No results found': 'Sin resultados',
      'Now': 'Ahora',
      'Plan "{title}" added to calendar ({count} scheduled workouts)':
          'Plan "{title}" añadido al calendario ({count} entrenamientos)',
      'Error saving plan: {error}': 'Error al guardar el plan: {error}',
      'WORKOUT TYPE:': 'TIPO DE ENTRENAMIENTO:',
      'Easy Run': 'Carrera suave',
      'Long Run': 'Tirada larga',
      'Workout name': 'Nombre del entrenamiento',
      'Decrease distance': 'Reducir distancia',
      'Increase distance': 'Aumentar distancia',
      'Time (min)': 'Tiempo (min)',
      'Decrease duration': 'Reducir duración',
      'Increase duration': 'Aumentar duración',
      'Notes / Workout description': 'Notas / Descripción',
      'Save day edits': 'Guardar cambios del día',
      'New running workout': 'Nuevo entrenamiento de carrera',
      '8 km easy run': '8 km carrera suave',
      'Original scanned plan text': 'Texto original escaneado del plan',
      'You can fix OCR errors from the photo and re-analyze the plan.':
          'Puedes corregir errores del OCR y volver a analizar el plan.',
      'Plan text': 'Texto del plan',
      'Re-analyze and recalculate': 'Reanalizar y recalcular',
      'Rename plan': 'Renombrar plan',
      'Plan title': 'Título del plan',
      'Focus: {focus}': 'Enfoque: {focus}',
      'Show original text': 'Mostrar texto original',
      'WEEKLY SCHEDULE (TAP TO EDIT)': 'HORARIO SEMANAL (TOCA PARA EDITAR)',
      '+ Add another day to plan': '+ Añadir otro día al plan',
      'Save to training calendar': 'Guardar en el calendario',
      'TOTAL RUNNING': 'CARRERA TOTAL',
      'RUNNING DAYS': 'DÍAS DE CARRERA',
      'Target: {dist}': 'Objetivo: {dist}',
      'Structured interval phases:': 'Fases estructuradas del intervalo:',
      'Cooldown': 'Enfriamiento',
      'Export error: {error}': 'Error de exportación: {error}',
      'Export intervals to watch': 'Exportar intervalos al reloj',
      'Send {name} directly to Garmin Connect, COROS, or Apple Watch.':
          'Envía {name} directamente a Garmin Connect, COROS o Apple Watch.',
      'For Forerunner, Fenix, Epix. Opens in Garmin Connect.':
          'Para Forerunner, Fenix, Epix. Se abre en Garmin Connect.',
      'watchOS 10+ structured workout file.':
          'Archivo de entrenamiento estructurado para watchOS 10+.',
      'For Pace, Apex, Vertix. Syncs via COROS app.':
          'Para Pace, Apex, Vertix. Se sincroniza con la app COROS.',
      'Daily & Circadian Patterns': 'Patrones diarios y circadianos',
      'Chronotype': 'Cronotipo',
      'Owl': 'Búho',
      'Neutral': 'Neutral',
      'Shift Work': 'Trabajo por turnos',
      'Rotating': 'Rotativo',
      'Night': 'Noche',
      'Preferred Workout Time': 'Hora preferida de entrenamiento',
      'Work Stress Score': 'Nivel de estrés laboral',
      'Burnout alert': 'Alerta de agotamiento',
      'Constraints & Flexibility': 'Limitaciones y flexibilidad',
      'Number of Kids': 'Número de hijos',
      'Daily Commute (min)': 'Desplazamiento diario (min)',
      'Weekend Flexibility': 'Flexibilidad de fin de semana',
      'Rigid schedule': 'Horario rígido',
      'Highly flexible': 'Muy flexible',
      'Early Wakeup Willingness': 'Disposición a madrugar',
      'Willing': 'Dispuesto',
      'Double-Day Tolerance': 'Tolerancia a doble sesión',
      'Work Peaks & Travel': 'Picos laborales y viajes',
      'Work Peak Periods': 'Periodos de carga laboral',
      'Travel Frequency': 'Frecuencia de viajes',
      'Frequent Jetlag Period': 'Periodo de jetlag frecuente',
      'Bad Sleep Days Per Week': 'Días de mal sueño por semana',
      'Weekly Auto Commute Hours': 'Horas semanales en coche',
      'Weekly Flight Hours': 'Horas semanales de vuelo',
      'Temporal Structures': 'Estructura semanal',
      'Specific High-Work Days': 'Días laborales exigentes',
      'Specific Family Days': 'Días familiares o sociales',
      'Mandatory Rest Days': 'Días obligatorios de descanso',
      'Athletic Track Available': 'Pista de atletismo disponible',
      'Hills Nearby': 'Colinas cercanas',
      'Treadmill / Trainer Access': 'Acceso a cinta o rodillo',
      'Safe Routes Nearby': 'Rutas seguras cercanas',
      'Sensitivities & Altitudes': 'Sensibilidades y altitud',
      'Seasonal Allergies': 'Alergias estacionales',
      'Residence Altitude (m)': 'Altitud de residencia (m)',
      'Race Altitude (m)': 'Altitud de carrera (m)',
      'Preferences & Surface': 'Preferencias y superficie',
      'Trail Technical Difficulty': 'Dificultad técnica del sendero',
      'Fragile': 'Frágil',
      'Ultra-tank': 'Alta resistencia',
      'Sprint Tolerance': 'Tolerancia al sprint',
      'Downhill Tolerance': 'Tolerancia a bajadas',
      'Strength Tolerance': 'Tolerancia a la fuerza',
      'Race Condition Readiness': 'Preparación para condiciones de carrera',
      'Race in Rain Readiness': 'Preparación para lluvia',
      'Race in Heat Readiness': 'Preparación para calor',
      'Race in Wind Readiness': 'Preparación para viento',
      'Active / Past Injury Map': 'Mapa de lesiones activas y previas',
      'Ankle History': 'Historial de tobillo',
      'Low-Back History': 'Historial lumbar',
      'Hip History': 'Historial de cadera',
      'Adherence & Willingness': 'Adherencia y disposición',
      'Mobility Willingness': 'Disposición a movilidad',
      'Gym Aversion': 'Aversión al gimnasio',
      'Data Logging Willingness': 'Disposición a registrar datos',
      'Sensor Willingness': 'Disposición a usar sensores',
      'Willingness to Cross-Train': 'Disposición a entrenamiento cruzado',
      'Dietary & Fasting Styles': 'Dieta y ayuno',
      'Vegetarian Diet': 'Dieta vegetariana',
      'Religious Fasting': 'Ayuno religioso',
      'GI Sensitivity': 'Sensibilidad gastrointestinal',
      'Metabolic & Medical': 'Metabólico y médico',
      'Weight Trend': 'Tendencia de peso',
      'Medication context': 'Contexto de medicación',
      'Blood Pressure context': 'Contexto de presión arterial',
      'Hormonal & Gender Context': 'Contexto hormonal y de género',
      'Menstrual Cycle Tracking': 'Seguimiento del ciclo menstrual',
      'Hormonal Context Notes': 'Notas sobre contexto hormonal',
      'Coaching Voice & Tone': 'Voz y tono del entrenador',
      'Coaching Tone': 'Tono del entrenador',
      'Instruction Length': 'Longitud de instrucciones',
      'Expertise Mode': 'Modo de experiencia',
      'Health vs Performance': 'Salud vs rendimiento',
      'Performance Motivation': 'Motivación de rendimiento',
      'Health Motivation': 'Motivación de salud',
      'Variety Need': 'Necesidad de variedad',
      'Race Psychology': 'Psicología de carrera',
      'Reaction to Failure': 'Reacción al fracaso',
      'Training History & Goals': 'Historial y objetivos',
      'Seasonal Goal A': 'Objetivo de temporada A',
      'Seasonal Goal B': 'Objetivo de temporada B',
      'Best Past Training Block': 'Mejor bloque de entrenamiento pasado',
      'Worst Past Training Block': 'Peor bloque de entrenamiento pasado',
      'Home Gym Equipment': 'Equipo de gimnasio en casa',
      'Select workout B to compare':
          'Seleccionar entrenamiento B para comparar',
      'Workout comparison': 'Comparación de entrenamientos',
      'Swap A ↔ B': 'Intercambiar A ↔ B',
      'AVERAGE HR': 'FC MEDIA',
      'Incomplete HR data': 'Datos de FC incompletos',
      'EFFICIENCY (EF)': 'EFICIENCIA (EF)',
      'Requires HR on both runs': 'Requiere FC en ambas carreras',
      'SPLITS PER KILOMETER': 'PARCIALES POR KILÓMETRO',
      'WORKOUT A': 'ENTRENAMIENTO A',
      'WORKOUT B': 'ENTRENAMIENTO B',
      'Search athletes': 'Buscar atletas',
      'Coach': 'Entrenador',
      'Coach picks': 'Selección del entrenador',
      'Aerobic Base': 'Base aeróbica',
      'Active recovery': 'Recuperación activa',
      'Coach rebuilt the week from your availability and data.':
          'El entrenador reconstruyó la semana a partir de tu disponibilidad y tus datos.',
      'Command Deck': 'Puente de mando',
      'Commitment loop reset.': 'Bucle de compromiso reiniciado.',
      'Complete and close': 'Completar y cerrar',
      'Connect CGM layer': 'Conectar capa CGM',
      'Connections are not enough. Decision quality is the goal.':
          'Las conexiones no bastan. El objetivo es la calidad de las decisiones.',
      'Content that knows when it matters.':
          'Contenido que sabe cuándo importa.',
      'Create a mission with its own target, social pressure, and consistency rule.':
          'Crea una misión con su propio objetivo, presión social y regla de constancia.',
      'Create custom habit': 'Crear hábito personalizado',
      'Custom habits let you turn coaching process into product: sunlight, caffeine cutoff, protein feedings, rehab work, breathwork, or any repeatable behaviour that moves outcomes.':
          'Los hábitos personalizados te permiten convertir el proceso de entrenamiento en producto: luz solar, hora límite de cafeína, tomas de proteína, trabajo de rehabilitación, respiración o cualquier conducta repetible que mueva los resultados.',
      'Customize': 'Personalizar',
      'Daily Tags And Notes': 'Etiquetas y notas diarias',
      'Daily cockpit': 'Cabina diaria',
      'Daily context saved': 'Contexto diario guardado',
      'Daily recovery check-in': 'Chequeo diario de recuperación',
      'Delete': 'Eliminar',
      'Details': 'Detalles',
      'Device Signal Command': 'Control de señales del dispositivo',
      'Doba opory na zemi': 'Tiempo de contacto con el suelo',
      'Draft suggested ticket': 'Redactar el ticket sugerido',
      'Drafting should feel like a return-worthy game loop, not just a tiny control buried inside athletics.':
          'El draft debería sentirse como un bucle de juego al que merece la pena volver, no como un control diminuto enterrado dentro del atletismo.',
      'EXCHANGES TIMING': 'TIMING DE LOS RELEVOS',
      'EXERGAMING & AUDIO ADVENTURE': 'EXERGAMING Y AVENTURA DE AUDIO',
      'Eat now': 'Comer ahora',
      'Edit': 'Editar',
      'Edit card details': 'Editar los datos de la ficha',
      'Enter your result to auto-calculate Scientific 5-Zones.':
          'Introduce tu resultado para calcular automáticamente las 5 zonas científicas.',
      'Estimated VDOT Score': 'Puntuación VDOT estimada',
      'Event Hub': 'Centro de eventos',
      'Execution runway': 'Margen de ejecución',
      'Export week to calendar': 'Exportar la semana al calendario',
      'FAN REACTION': 'REACCIÓN DE LOS FANS',
      'FEATURE POPULARITY (ACCESS COUNT)': 'POPULARIDAD DE FUNCIONES (ACCESOS)',
      'FINISH & ATTACH': 'FINALIZAR Y ADJUNTAR',
      'FINISH PLANE (100.000m)': 'PLANO DE META (100.000m)',
      'Fantasy Athletics': 'Atletismo fantasy',
      'Featured lesson': 'Lección destacada',
      'First-week focus': 'Foco de la primera semana',
      'Fitness Cookbook': 'Recetario fitness',
      'Forecast Command': 'Centro de previsión',
      'Forge a challenge': 'Forjar un reto',
      'Forms that turn into priority, not paperwork.':
          'Formularios que se convierten en prioridad, no en papeleo.',
      'Formula: Max HR = 220 - Age is just an estimate. For accurate zones, do a max HR test.':
          'Fórmula: FC máx. = 220 - edad es solo una estimación. Para zonas precisas, hazte una prueba de FC máxima.',
      'GPS Route & Elevation Tracker': 'Rastreador de ruta GPS y desnivel',
      'Game': 'Juego',
      'Glance first': 'Primero el vistazo',
      'Glucose Command Center': 'Glucosa y metabolismo',
      'Glucose checkpoint added': 'Punto de control de glucosa añadido',
      'HEALTH SCORE': 'PUNTUACIÓN DE SALUD',
      'HISTORICAL PROGRESS ESTIMATES': 'ESTIMACIONES HISTÓRICAS DE PROGRESO',
      'HOTOVO': 'LISTO',
      'Habit completion': 'Cumplimiento de hábitos',
      'Habits & Check-ins Command': 'Centro de hábitos y registros',
      'Head Coach': 'Entrenador jefe',
      'Health Records Vault': 'Bóveda de registros de salud',
      'Healthy': 'Saludable',
      'High': 'Alto',
      'Hydration': 'Hidratación',
      'Hydration liters': 'Hidratación en litros',
      'INCOMING': 'ENTRANTE',
      'INJURY RISK': 'RIESGO DE LESIÓN',
      'Import route from file': 'Importar ruta desde archivo',
      'Inspect feature popularity, live latency budgets, and health scores.':
          'Revisa la popularidad de las funciones, los presupuestos de latencia en vivo y las puntuaciones de estado.',
      'Install Health Connect': 'Instalar Health Connect',
      'KOMPLET': 'PACK',
      'Koupit': 'Comprar',
      'Koupit komplet': 'Comprar el pack',
      'L/R BALANC DOPADU': 'EQUILIBRIO DE IMPACTO L/R',
      'LIVE API TRACING BUFFER (CIRCULAR LOG)':
          'BÚFER DE TRAZAS DE API EN VIVO (LOG CIRCULAR)',
      'LIVE LATENCY VS PERFORMANCE BUDGETS':
          'LATENCIA EN VIVO FRENTE A PRESUPUESTOS DE RENDIMIENTO',
      'LOCKED': 'BLOQUEADO',
      'Lab panel added to Health Records Vault':
          'Panel de laboratorio añadido a la bóveda de historial médico',
      'Launch forged challenge': 'Lanzar el reto forjado',
      'Launch intake': 'Iniciar la evaluación inicial',
      'Lesson board': 'Tablón de lecciones',
      'Library connection': 'Conexión con la biblioteca',
      'Live Glassmorphic Editor': 'Editor glassmorphic en vivo',
      'Live Race Companion': 'Acompañante de carrera en vivo',
      'Log Glucose Value': 'Registrar valor de glucosa',
      'Low': 'Bajo',
      'Manual glucose checkpoint added':
          'Punto de control manual de glucosa añadido',
      'Mark complete': 'Marcar como completado',
      'Mark reviewed': 'Marcar como revisado',
      'Meet signal board': 'Panel de señales de la competición',
      'Mud and dirt splatters from tartan shoes accumulate dynamically in real time on the athlete uniform kit and skin. Heavy splattering indicates a wet, high-effort race.':
          'Las salpicaduras de barro y suciedad de las zapatillas sobre el tartán se acumulan de forma dinámica y en tiempo real sobre la equipación y la piel del atleta. Una salpicadura intensa indica una carrera mojada y a máximo esfuerzo.',
      'NASAZENO': 'EQUIPADO',
      'NOW': 'AHORA',
      'Next best moves': 'Siguientes mejores pasos',
      'No POST request traces captured in circular buffer yet.':
          'Todavía no hay trazas de solicitudes POST capturadas en el búfer circular.',
      'No background sync jobs registered yet.':
          'Todavía no hay tareas de sincronización en segundo plano registradas.',
      'No data': 'Sin datos',
      'No feature access events recorded yet.':
          'Todavía no se han registrado eventos de acceso a funciones.',
      'Not enough quality running data yet. VO2max is now estimated mainly from your strongest usable efforts, so easy recovery runs should not drag the value down as much.':
          'Todavía no hay suficientes datos de carrera de calidad. Ahora el VO2max se estima sobre todo a partir de tus esfuerzos utilizables más fuertes, así que los rodajes suaves de recuperación no deberían bajar tanto el valor.',
      'Not just checkboxes. Each habit keeps a target, streak, and weekly consistency so execution is obvious at a glance.':
          'No son solo casillas. Cada hábito guarda un objetivo, una racha y la constancia semanal, así que la ejecución se ve de un vistazo.',
      'Nutrition Lead': 'Responsable de nutrición',
      'OFFICIAL TV GRIT & WEAR TELEMETRY':
          'TELEMETRÍA DE TV OFICIAL DE GARRA Y DESGASTE',
      'OFFICIAL TV PHOTO FINISH TIMING':
          'CRONOMETRAJE OFICIAL DE TV CON FOTO FINISH',
      'OUTGOING': 'SALIENTE',
      'Open World Athletics profile': 'Abrir el perfil de World Athletics',
      'Open app settings': 'Abrir ajustes de la app',
      'Open resource': 'Abrir recurso',
      'Operating modes that make the next day executable.':
          'Modos de funcionamiento que hacen ejecutable el día siguiente.',
      'PAUSE': 'PAUSA',
      'PLACE': 'PUESTO',
      'POSTGRES DATA METRICS': 'MÉTRICAS DE DATOS DE POSTGRES',
      'PRO': 'PRO',
      'PUSH LIVE ACTIVITY TO OS': 'ENVIAR LIVE ACTIVITY AL OS',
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
      'Post-workout': 'Post-entrenamiento',
      'Pre-built logic for the days that usually go sideways.':
          'Lógica preconfigurada para los días que suelen torcerse.',
      'Pre-workout': 'Antes del entrenamiento',
      'Preload the week before randomness writes it for you.':
          'Prepara la semana antes de que el azar la escriba por ti.',
      'Protect first': 'Proteger primero',
      'Protein days': 'Días de proteína',
      'Protocol Command': 'Mando de protocolo',
      'Protocol activated.': 'Protocolo activado.',
      'Push payload': 'Enviar payload',
      'RECOMMENDED NEXT STEPS': 'PRÓXIMOS PASOS RECOMENDADOS',
      'RECOVERY TREND': 'TENDENCIA DE RECUPERACIÓN',
      'RESUME': 'REANUDAR',
      'REWARDS': 'RECOMPENSAS',
      'RIVALS': 'RIVALES',
      'RUNCYRA': 'RUNCYRA',
      'RUNCYRA PRO': 'RUNCYRA PRO',
      'RUNCYRA SPOTLIGHT': 'RUNCYRA SPOTLIGHT',
      'Raise an alert only when the data and context really justify it.':
          'Lanza una alerta solo cuando los datos y el contexto realmente lo justifiquen.',
      'Record route live with GPS': 'Grabar la ruta en vivo con GPS',
      'Recovery Center': 'Centro de recuperación',
      'Recovery Dashboard': 'Panel de recuperación',
      'Recovery check-in saved.': 'Check-in de recuperación guardado.',
      'Refresh signal map': 'Actualizar el mapa de señales',
      'Remove': 'Quitar',
      'Replaying API Request...': 'Reproduciendo solicitud API...',
      'Reset commitment loop': 'Restablecer el bucle de compromiso',
      'Resource Vault Command': 'Control de la bóveda de recursos',
      'Result copied to clipboard — paste anywhere to share!':
          'Resultado copiado al portapapeles — ¡pégalo donde quieras para compartirlo!',
      'Review Inbox Command': 'Revisar bandeja de entrada',
      'Review health records': 'Revisar los registros de salud',
      'Riegel Race Predictions': 'Predicciones de carrera de Riegel',
      'Route recorded successfully': 'Ruta registrada correctamente',
      'Runcyra PLUS': 'Runcyra PLUS',
      'Runcyra PRO': 'Runcyra PRO',
      'SAVE ROUTE': 'GUARDAR RUTA',
      'SOIL MUD SPLATTER': 'SALPICADURAS DE BARRO',
      'START': 'INICIAR',
      'START GPS TRACKING': 'INICIAR SEGUIMIENTO GPS',
      'SYNC RUN RESILIENCY RATIO':
          'SINCRONIZAR RATIO DE RESILIENCIA DE CARRERA',
      'Save changes': 'Guardar cambios',
      'Save habit': 'Guardar hábito',
      'Save surface preset': 'Guardar preajuste de superficie',
      'Scenario Planner': 'Planificador de escenarios',
      'Section': 'Sección',
      'Send to calendar': 'Enviar al calendario',
      'Set the direction once so the app can feel like a daily athlete system instead of a generic dashboard.':
          'Define la dirección una sola vez para que la app se sienta como un sistema diario de atleta y no como un panel genérico.',
      'Share athlete card': 'Compartir tarjeta del atleta',
      'Share customized PNG': 'Compartir PNG personalizado',
      'Simulate DB Outage (Degraded Mode)':
          'Simular caída de la BD (modo degradado)',
      'Sleep Command Center': 'Sueño y recuperación',
      'Sleep & Circadian Rhythm': 'Sueño y ritmo circadiano',
      'Sleep Architecture': 'Arquitectura del sueño',
      'Biomarkers & Lab Records': 'Biomarcadores y registros de laboratorio',
      'Health Records': 'Registros de salud',
      'Starter Lab Panels': 'Paneles de laboratorio iniciales',
      'Priority Biomarkers': 'Biomarcadores prioritarios',
      'Circadian Wake Anchor': 'Ancla circadiana de despertar',
      'Sleep Metrics': 'Métricas del sueño',
      'Sleep Schedule': 'Horario de sueño',
      'Recovery Insights': 'Análisis de recuperación',
      'Smart Wake Flexibility': 'Flexibilidad del despertar inteligente',
      'Sponsor contract has ended — find a new deal!':
          'El contrato de patrocinio ha terminado — ¡busca un nuevo acuerdo!',
      'Stable': 'Estable',
      'Start My Athlete System': 'Iniciar mi sistema de atleta',
      'Story Export': 'Exportar a historia',
      'Streak': 'Racha',
      'Submit to review inbox': 'Enviar a la bandeja de revisión',
      'Support signals': 'Señales de apoyo',
      'Surface payload bridge': 'Mostrar el puente de payload',
      'Surfaces that show the right thing first.':
          'Superficies que muestran primero lo importante.',
      'Swipe through the workouts the coach thinks matter most right now.':
          'Desliza por los entrenamientos que el entrenador considera más importantes ahora mismo.',
      'Synchronizace Live Activity s OS...':
          'Sincronizando Live Activity con el OS...',
      'TEAM RECORD': 'RÉCORD DEL EQUIPO',
      'TOTAL TIME': 'TIEMPO TOTAL',
      'TYP DOPADU (VOLBA PRO SIMULACI):':
          'TIPO DE IMPACTO (SELECCIÓN PARA LA SIMULACIÓN):',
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
      'This command layer is intentionally short-form: the resource should be something you can actually use today, not something that lives in backlog guilt.':
          'Esta capa de mando es corta a propósito: el recurso debe ser algo que puedas usar hoy mismo, no algo que se quede en el backlog dándote mala conciencia.',
      'This hub is stronger than a normal badge page because it shows active runway, momentum, and the next unlock path across training, nutrition, and habits at the same time.':
          'Este centro es más potente que una página de insignias normal porque muestra a la vez el margen activo, el impulso y la siguiente ruta de desbloqueo en entrenamiento, nutrición y hábitos.',
      'This layer makes your app feel coached without paying for AI: daily control, weekly consistency, recovery friction, and behavioural follow-through in one place.':
          'Esta capa hace que tu app se sienta entrenada sin pagar por AI: control diario, constancia semanal, fricción de recuperación y seguimiento del comportamiento en un solo lugar.',
      'This screen turns raw health-store samples into recovery context, hidden load, and trend structure instead of isolated numbers.':
          'Esta pantalla convierte las muestras brutas del health store en contexto de recuperación, carga oculta y estructura de tendencia, en lugar de números aislados.',
      'Time': 'Tiempo',
      'Timeline': 'Cronología',
      'Today': 'Hoy',
      'Toggles client-side and server-side fallback resilience mechanisms.':
          'Activa o desactiva los mecanismos de resiliencia de reserva del cliente y del servidor.',
      'Tracked meet lanes': 'Calles de competición registradas',
      'Training rhythm': 'Ritmo de entrenamiento',
      'UNUSED FEATURES (PRUNING OPPORTUNITIES)':
          'FUNCIONES SIN USO (OPORTUNIDADES DE PODA)',
      'Unfollow': 'Dejar de seguir',
      'Use this as a runway, not a second brain. The goal is to reduce friction before the race, not create more browsing.':
          'Úsalo como pista de despegue, no como segundo cerebro. El objetivo es reducir la fricción antes de la carrera, no generar más navegación.',
      'VE SLOTU': 'EN LA RANURA',
      'SPUSTIT ŠTAFETU': 'INICIAR RELEVOS',
      'SPUSTIT VÍCEBOJ': 'INICIAR PRUEBAS COMBINADAS',
      'Aktivní': 'Activo',
      'Neaktivní': 'Inactivo',
      'Kapitán': 'Capitán',
      'Sprinter': 'Velocista',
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
      'View details': 'Ver detalles',
      'WEEKLY BIOMETRICAL AURA CREATOR (WRAPPED)':
          'CREADOR SEMANAL DE AURA BIOMÉTRICA (WRAPPED)',
      'WELCOME BACK': 'BIENVENIDO DE NUEVO',
      'WORLD RECORD': 'RÉCORD MUNDIAL',
      'Waiting for live HTTP requests to populate latency metrics...':
          'Esperando peticiones HTTP en vivo para rellenar las métricas de latencia...',
      'Wake Anchor Time': 'Hora ancla de despertar',
      'Wake first': 'Despertarse primero',
      'Watch': 'Vigilar',
      'Weekly Autopilot': 'Autopiloto semanal',
      'Weekly OS': 'OS semanal',
      'Welcome to RUNCYRA': 'Bienvenido a RUNCYRA',
      'What happens next': 'Qué pasa después',
      'Whole recipe': 'Receta entera',
      'Why the center says this': 'Por qué el centro dice esto',
      'Why this profile matters': 'Por qué importa este perfil',
      'Widget Studio': 'Estudio de widgets',
      'Your adaptive dashboard': 'Tu panel adaptativo',
      'Zone': 'Zona',
      'days': 'días',
      'min/km': 'min/km',
      'The Wake Anchor acts as a circadian rhythm stabilizer. By setting a fixed wake-up anchor, you align your body\'s biological clock, which stabilizes melatonin release, makes sleep onset easier, and increases sleep efficiency.':
          'El Ancla de Despertar estabiliza el ritmo circadiano. Con una hora fija de despertar alineas tu reloj biológico, lo que estabiliza la liberación de melatonina, facilita conciliar el sueño y aumenta la eficiencia del descanso.',
      'You have the right to:\n\n• Access your personal data\n• Correct inaccurate data\n• Delete your account and data\n• Export your data in a portable format\n• Opt out of certain data collection\n\nTo exercise these rights, please contact us through the app.':
          'Tienes derecho a:\n\n• Acceder a tus datos personales\n• Corregir datos inexactos\n• Eliminar tu cuenta y tus datos\n• Exportar tus datos en un formato portable\n• Rechazar cierta recopilación de datos\n\nPara ejercer estos derechos, contáctanos a través de la app.',
      'Your data is stored securely using industry-standard encryption. We use AWS Serverless as our backend service provider, which maintains appropriate security certifications and protocols.\n\nYou can export or delete your data at any time through the app settings.':
          'Tus datos se almacenan de forma segura con cifrado estándar del sector. Usamos AWS Serverless como proveedor de backend, que mantiene las certificaciones y los protocolos de seguridad adecuados.\n\nPuedes exportar o eliminar tus datos cuando quieras desde los ajustes de la app.',
      'Here\'s what happened': 'Esto es lo que pasó',
      'This section hit a snag.\nTry again in a moment.':
          'Esta sección falló.\nInténtalo de nuevo en un momento.',
      'To use certain features of the App, you may need to create an account. You are responsible for:\n\n• Maintaining the confidentiality of your login credentials\n• All activities that occur under your account\n• Notifying us immediately of any unauthorized use\n\nWe reserve the right to suspend or terminate accounts that violate these terms.':
          'Para usar ciertas funciones de la App puede que necesites crear una cuenta. Eres responsable de:\n\n• Mantener la confidencialidad de tus credenciales\n• Toda actividad que ocurra en tu cuenta\n• Avisarnos de inmediato de cualquier uso no autorizado\n\nNos reservamos el derecho de suspender o cerrar cuentas que incumplan estos términos.',
      'Open the lab and health vault so recovery decisions can lean on longer-horizon biological context, not only today\'s live device signals.':
          'Abre el laboratorio y la bóveda de salud para que las decisiones de recuperación se apoyen en un contexto biológico de mayor horizonte, no solo en las señales en vivo de hoy.',
      'Today\'s operating habits': 'Hábitos operativos de hoy',
      'Save today\'s check-in': 'Guardar el check-in de hoy',
      'We collect information you provide directly to us, such as:\n\n• Account information (name, email, profile picture)\n• Training data (activities, routes, heart rate, pace, elevation)\n• Equipment information (shoes, bikes)\n• Personal records and achievements\n\nWe also collect data from connected services like Strava, including your activities and performance metrics.':
          'Recopilamos la información que nos das directamente, por ejemplo:\n\n• Datos de la cuenta (nombre, correo, foto de perfil)\n• Datos de entrenamiento (actividades, rutas, frecuencia cardíaca, ritmo, desnivel)\n• Datos del equipamiento (zapatillas, bicicletas)\n• Récords personales y logros\n\nTambién recopilamos datos de servicios conectados como Strava, incluidas tus actividades y métricas de rendimiento.',
      'We use the information we collect to:\n\n• Provide, maintain, and improve our services\n• Track your training progress and performance\n• Calculate training zones, streaks, and achievements\n• Sync data with connected third-party services\n• Send you notifications about your training\n• Ensure data accuracy and security':
          'Usamos la información que recopilamos para:\n\n• Prestar, mantener y mejorar nuestros servicios\n• Seguir tu progreso y rendimiento en el entrenamiento\n• Calcular zonas de entrenamiento, rachas y logros\n• Sincronizar datos con servicios de terceros conectados\n• Enviarte notificaciones sobre tu entrenamiento\n• Garantizar la precisión y la seguridad de los datos',
      'The App provides fitness tracking and analytics tools. While we strive to ensure data accuracy, we cannot guarantee the precision of all measurements (heart rate, pace, distance, elevation, etc.). Use the data as a reference tool, not as medical or professional advice.\n\nConsult with qualified professionals for training programs, health assessments, or any medical concerns.':
          'La App ofrece herramientas de seguimiento y análisis de la forma física. Aunque procuramos que los datos sean exactos, no podemos garantizar la precisión de todas las mediciones (frecuencia cardíaca, ritmo, distancia, desnivel, etc.). Usa los datos como referencia, no como consejo médico o profesional.\n\nConsulta a profesionales cualificados para planes de entrenamiento, evaluaciones de salud o cualquier problema médico.',
      'You agree to use the App only for lawful purposes and in accordance with these Terms. You shall not:\n\n• Use the App in any way that violates applicable laws\n• Attempt to gain unauthorized access to any systems\n• Interfere with or disrupt the App or servers\n• Transmit any harmful code or malicious content\n• Impersonate any person or entity':
          'Aceptas usar la App solo con fines lícitos y conforme a estos Términos. No debes:\n\n• Usar la App de forma que infrinja las leyes aplicables\n• Intentar acceder sin autorización a ningún sistema\n• Interferir con la App o los servidores ni perturbarlos\n• Transmitir código dañino o contenido malicioso\n• Suplantar a ninguna persona o entidad',
      'Apply & Replan': 'Aplicar y replanificar',
      'Calculate': 'Calcular',
      'Coaching Profile & Context': 'Perfil de entrenamiento y contexto',
      'Coaching Profile updated & synced. Plan is recalculating!':
          '¡Perfil de entrenamiento actualizado y sincronizado! El plan se está recalculando.',
      'Edit Pace Zones': 'Editar zonas de ritmo',
      'FINISHED': 'TERMINADO',
      'Max (slower)': 'Máx (más lento)',
      'Min (faster)': 'Mín (más rápido)',
      'No matching actions or screens found.':
          'No se encontraron acciones ni pantallas coincidentes.',
      'Pinned screen to top': 'Pantalla fijada arriba',
      'Recent activity data is loading...':
          'Cargando los datos de actividad recientes...',
      'Search...': 'Buscar...',
      'System Health & Diagnostics': 'Estado del sistema y diagnóstico',
      'Training zones': 'Zonas de entrenamiento',
      'Unpinned screen': 'Pantalla desfijada',
      // Interpolated templates: trWith / trPlural placeholders, not
      // Dart interpolation — see TranslatableString.trWith.
      'Add to {meal}': 'Añadir a: {meal}',
      'Add {discipline} Record': 'Añadir récord de {discipline}',
      'Combo: x{count}': 'Combo: x{count}',
      'Contains {discipline}': 'Incluye {discipline}',
      'Creator export failed: {error}': 'Error al exportar el creador: {error}',
      'Current: {phase}': 'Actual: {phase}',
      'Decision for {date}. The coach is combining training data with your readiness check-in.':
          'Decisión para {date}. El entrenador combina los datos de entrenamiento con tu check-in de preparación.',
      'Delete "{performance}" from {discipline}?':
          '¿Eliminar «{performance}» de {discipline}?',
      'Edit {discipline} Record': 'Editar récord: {discipline}',
      'Edit {food}': 'Editar {food}',
      'Google sign-in failed: {error}':
          'Error al iniciar sesión con Google: {error}',
      'Import failed: {error}': 'Error al importar: {error}',
      'Imported {n} activity|Imported {n} activities|Imported {n} activities':
          '{n} actividad importada|{n} actividades importadas|{n} actividades importadas',
      'Last sync error: {error}': 'Error de la última sincronización: {error}',
      'Low {low}%  •  Moderate {moderate}%  •  High {high}%':
          'Baja {low}%  •  Moderada {moderate}%  •  Alta {high}%',
      'Most neglected right now: {discipline}.':
          'La más descuidada ahora mismo: {discipline}.',
      'New {imported} • Replaced {replaced} • Upgraded {upgraded} • Removed {removed}':
          'Nuevos {imported} • Reemplazados {replaced} • Mejorados {upgraded} • Eliminados {removed}',
      'Nutrients per {amount}{unit}': 'Nutrientes por {amount}{unit}',
      'Open conquest map • {reset}': 'Abrir el mapa de conquista • {reset}',
      'Quick add as {category} even if the exact database item is missing.':
          'Añádelo rápido como {category} aunque falte el elemento exacto en la base de datos.',
      'Scanned item looks like {scanned}, but you are in {category}.':
          'El artículo escaneado parece {scanned}, pero estás en {category}.',
      'Show only matches for: {discipline}':
          'Mostrar solo competiciones para: {discipline}',
      'Story export failed: {error}':
          'La exportación de la story ha fallado: {error}',
      'Success: {definition}': 'Éxito: {definition}',
      'Sync done: {imported} new, {replaced} replaced, {upgraded} upgraded, {skipped} skipped, {duplicates} duplicates removed.':
          'Sincronización completada: {imported} nuevas, {replaced} reemplazadas, {upgraded} mejoradas, {skipped} omitidas, {duplicates} duplicados eliminados.',
      'Sync failed: {error}': 'La sincronización ha fallado: {error}',
      'TOP RESULTS: {discipline}': 'MEJORES RESULTADOS: {discipline}',
      'This estimate watches the activities you already have and every new one you add, but it currently needs steady running sessions with distance and time to calculate a reliable VO2max trend. Filtered activities in view: {count}.':
          'Esta estimación tiene en cuenta las actividades que ya tienes y cada nueva que añadas, pero por ahora necesita sesiones de carrera constantes con distancia y tiempo para calcular una tendencia fiable de VO2max. Actividades filtradas en la vista: {count}.',
      'Trap: {trap}': 'Trampa: {trap}',
      'Travel days before race: {days}':
          'Días de viaje antes de la carrera: {days}',
      '{athlete} already has enough live proof to turn progress into social output.':
          '{athlete} ya tiene suficientes pruebas en vivo para convertir el progreso en contenido social.',
      '{athlete} is one of the live names shaping the {discipline} story right now. This is exactly the kind of athletics signal worth tracking and sharing.':
          '{athlete} es uno de los nombres del momento que están dando forma a la historia de {discipline}. Justo el tipo de señal del atletismo que vale la pena seguir y compartir.',
      '{athlete} owns the current spotlight lead with {mark} from {venue}. Reopening this board should feel like checking a live athletics cover, not a static table.':
          '{athlete} lidera ahora mismo con {mark} ({venue}). Este tablero debería sentirse como una portada de atletismo en vivo, no como una tabla estática.',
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
      '{n} tracked athlete|{n} tracked athletes|{n} tracked athletes':
          '{n} atleta seguido|{n} atletas seguidos|{n} atletas seguidos',
      '{title} • {current}/{target} • {participants} athletes':
          '{title} • {current}/{target} • {participants} atletas',
      '{venue} • {surface} • travel {days} d':
          '{venue} • {surface} • viaje {days} d',
      '{zone} held {percentage}% of the session.':
          '{zone} ocupó el {percentage}% de la sesión.',
      'A deeper read of your last {n} day.|A deeper read of your last {n} days.|A deeper read of your last {n} days.':
          'Un análisis más profundo de tu último {n} día.|Un análisis más profundo de tus últimos {n} días.|Un análisis más profundo de tus últimos {n} días.',
      'Add your own context for {day}.{month}.{year} so score changes make more sense later.':
          'Añade tu propio contexto para el {day}.{month}.{year} para que los cambios de puntuación tengan más sentido después.',
      'COLLECTION {name}': 'COLECCIÓN {name}',
      'Exchange {leg} / {total}': 'Relevo {leg} / {total}',
      'GPS Route Attached: {distance} km, +{elevation} m elevation gain!':
          'Ruta GPS adjuntada: {distance} km, +{elevation} m de desnivel positivo!',
      'GPS Route Attached: {distance} mi, +{elevation} ft elevation gain!':
          'Ruta GPS adjuntada: {distance} mi, +{elevation} ft de desnivel positivo!',
      'Latest {latest} • best window {window}':
          'Último {latest} • mejor rango {window}',
      'Official timing cross-validation verified place {place} at exactly {time} seconds.':
          'El cronometraje oficial verificó el puesto {place} en exactamente {time} segundos.',
      'Still missing: {signals}': 'Todavía falta: {signals}',
      'Target count: {count}': 'Recuento objetivo: {count}',
      'VIRAL MOMENT: {reason}': 'MOMENTO VIRAL: {reason}',
      'Vulnerability: {risk}%': 'Vulnerabilidad: {risk}%',
      '{challenge} claimed! +{xp} XP  +{coins}🪙':
          '¡{challenge} reclamado! +{xp} XP  +{coins}🪙',
      '{minutes} min • {kcal} kcal • {protein} g protein':
          '{minutes} min • {kcal} kcal • {protein} g de proteína',
      '{n} export|{n} exports|{n} exports':
          '{n} exportación|{n} exportaciones|{n} exportaciones',
      '{n} min|{n} mins|{n} mins': '{n} min|{n} min|{n} min',
      '{n} recent session is currently feeding this academy state.|{n} recent sessions are currently feeding this academy state.|{n} recent sessions are currently feeding this academy state.':
          '{n} sesión reciente alimenta actualmente este estado de la academia.|{n} sesiones recientes alimentan actualmente este estado de la academia.|{n} sesiones recientes alimentan actualmente este estado de la academia.',
      '{percent}% to goal': '{percent}% hacia el objetivo',
      '{ranks} · {slots} ve slotech': '{ranks} · {slots} en ranuras',
      '{state} recovery state': 'Estado de recuperación: {state}',
      '{tier} tier · Based on your best personal record ({distance}m in {time})':
          'Nivel {tier} · según tu mejor récord personal ({distance} m en {time})',
      '{unlocked} OF {total} UNLOCKED': '{unlocked} DE {total} DESBLOQUEADOS',
      'Level {from} to level {to}': 'Del nivel {from} al nivel {to}',
      'Lane {lane}': 'Calle {lane}',
      'Prestige {prestige}': 'Prestigio {prestige}',
      'Gap: {gap}': 'Brecha: {gap}',
      'Server Time: {time}': 'Hora del servidor: {time}',
      'Week {week}': 'Semana {week}',
      '{source} • {count} biomarkers': '{source} • biomarcadores: {count}',
      '{count} IN BUFFER': '{count} EN BÚFER',
      '{n} Kudos|{n} Kudos|{n} Kudos': '{n} aplauso|{n} aplausos|{n} aplausos',
      '{count} quality runs contributed to this estimate in {range}. The model now leans on your best recent valid efforts, so rebuilding fitness after a break should look more like a controlled rise instead of being flattened by easy days.':
          'A esta estimación han contribuido {count} carreras de calidad ({range}). El modelo ahora se apoya en tus mejores esfuerzos válidos recientes, así que recuperar la forma tras un parón debería verse como una subida controlada en vez de quedar aplanada por los días suaves.',
      'Why now: {reason}': 'Por qué ahora: {reason}',
      'Week {week} · {round} · {event}': 'Semana {week} · {round} · {event}',
      'Load: {load}%': 'Carga: {load}%',
      'Time: {time}': 'Hora: {time}',
      '{n} Comment|{n} Comments|{n} Comments':
          '{n} comentario|{n} comentarios|{n} comentarios',
      'Export failed: {error}': 'Error al exportar: {error}',
      'Athlete card export failed: {error}':
          'Error al exportar la tarjeta del atleta: {error}',
      'COACH — {phase}': 'ENTRENADOR — {phase}',
      'Error saving configuration: {error}':
          'Error al guardar la configuración: {error}',
      'Time Saved: -{seconds}s': 'Tiempo ahorrado: -{seconds}s',
      '{delta} fans': '{delta} fans',
      'Recommended: {type}': 'Recomendado: {type}',
      'Exchange {number}': 'Relevo {number}',
      'Wind {wind}': 'Viento {wind}',
      'Energy: {energy}%': 'Energía: {energy}%',
      '{n} call|{n} calls|{n} calls': '{n} llamada|{n} llamadas|{n} llamadas',
      '{n} pt|{n} pts|{n} pts': '{n} pto|{n} ptos|{n} ptos',
      'Unlocked {date}': 'Desbloqueado {date}',
      'Next unlock: {title}': 'Próximo desbloqueo: {title}',
      '{event} · Week {week}': '{event} · semana {week}',
      'SEASON {season}': 'TEMPORADA {season}',
      '{window} · {count} participants': '{window} · participantes: {count}',
      'Flow {level}/4': 'Flujo {level}/4',
      'Failed to set degradation simulation: {error}':
          'No se pudo configurar la simulación de degradación: {error}',
      '{n} module|{n} modules|{n} modules':
          '{n} módulo|{n} módulos|{n} módulos',
      'START SEASON {season}': 'INICIAR TEMPORADA {season}',
      'Use "{query}"': 'Usar "{query}"',
      'Target: {value}': 'Objetivo: {value}',
      'Cycle log updated: {symptom}':
          'Registro del ciclo actualizado: {symptom}',
      'REPLAY RESULT: {code}': 'RESULTADO DE LA REPETICIÓN: {code}',
      'SEASON {season} CALENDAR': 'CALENDARIO DE LA TEMPORADA {season}',
      'Injury: {status} — performance penalty applies':
          'Lesión: {status} — se aplica una penalización al rendimiento',
      'Participants: {count}': 'Participantes: {count}',
      'Replay failed: {error}': 'Error al reproducir: {error}',
      'fresh venue': 'sede reciente',
      'latest mark': 'última marca',
      'hot country': 'país destacado',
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
      'Surface presets': 'Plantillas de superficies',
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
      'Close tactics': 'Cerrar táctica',
      'Easy Recovery': 'Recuperación fácil',
      'Active days': 'Días activos',
      'Select activities': 'Seleccionar actividades',
      'Import {n} activities': 'Importar {n} actividades',
      'Voice Input': 'Entrada de voz',
      'Processing...': 'Procesando...',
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
      'Open streaks': 'Abrir rachas',
      'Weekly guardrails': 'Límites semanales',
      'Open overlay studio': 'Abrir estudio de capas',
      'Sharing...': 'Compartiendo...',
      'Generate a clean shareable story card from this activity in seconds.':
          'Genera una tarjeta de historia compartible y limpia de esta actividad en segundos.',
      'Ideal for a PB run, race result, long run, or clean comeback post.':
          'Ideal para mejor marca personal, resultado de carrera, tirada larga o publicación de regreso.',
      'None': 'Ninguno',
      'Unmatched gear ID': 'ID de equipamiento no vinculado',
      'Select gear': 'Seleccionar equipamiento',
      'Gear updated': 'Equipamiento actualizado',
      'Session timeout': 'Tiempo de espera de sesión',
      'Auto-lock timeout after inactivity':
          'Bloqueo automático tras inactividad',
      'Session expiring soon': 'La sesión caducará pronto',
      'Your session will lock soon due to inactivity.':
          'Tu sesión se bloqueará pronto por inactividad.',
      'Extend session': 'Extender sesión',
      'Disable timeout': 'Desactivar límite',
      'Undo': 'Deshacer',
      'Delete meal?': '¿Eliminar comida?',
      'Delete race event?': '¿Eliminar carrera?',
      'Reset commitment loop?': '¿Restablecer ciclo de compromiso?',
      'Remove follower?': '¿Eliminar seguidor?',
      'Disconnect CGM?': '¿Desconectar CGM?',
      'Clear active protocol?': '¿Borrar protocolo activo?',
      'Delete privacy zone?': '¿Eliminar zona de privacidad?',
      'Remove hydration entry?': '¿Quitar registro de hidratación?',
      'Exercise removed': 'Ejercicio eliminado',
      'Day removed': 'Día eliminado',
      'Route removed': 'Ruta eliminada',
      'Delete preset?': '¿Eliminar preajuste?',
      'Voice Coach Volume': 'Volumen del entrenador de voz',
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
      'Olympic Starter Pack ⚡️': 'Paquete de inicio olímpico ⚡️',
      'Exclusive bundle for a rocket start and streak protection.':
          'Paquete exclusivo para un inicio explosivo y protección de racha.',
      'Diamonds': 'Diamantes',
      'Energy EC': 'Energía EC',
      'Streak Shield': 'Escudo de racha',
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
      'Send support email to {email}': 'Enviar correo de soporte a {email}',
      'Fan': 'Aficionado',
      'Live Beacon is unavailable in offline mode.':
          'Live Beacon no está disponible sin conexión.',
      'Track my live workout ({athlete}) on RunCyra Live Beacon: {url}':
          'Sigue mi entrenamiento en vivo ({athlete}) en RunCyra Live Beacon: {url}',
      'Give me a tough challenge!': '¡Dame un reto difícil!',
      'How do I push through fatigue?': '¿Cómo supero la fatiga?',
      'Why run block starts?': '¿Por qué entrenar salidas de tacos?',
      'How should I breathe today?': '¿Cómo debo respirar hoy?',
      'How to calm my mind before a race?':
          '¿Cómo calmar la mente antes de una carrera?',
      'What to do for calf tightness?':
          '¿Qué hacer ante sobrecarga en el gemelo?',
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
      'Signing out clears local data from this device after syncing your profile, plans, and settings. Device-only encrypted records (raw GPS routes, health/clinical logs, workouts, and nutrition logs) are not uploaded to cloud backup and will be removed.':
          'Al cerrar sesión se borran los datos locales tras sincronizar tu perfil, planes y ajustes. Los registros cifrados solo en el dispositivo (rutas GPS sin procesar, datos de salud, entrenamientos y nutrición) no se suben a la nube y se eliminarán.',
      'Cloud backup incomplete': 'Copia en la nube incompleta',
      'Cloud sync could not finish (Offline Mode or unavailable connection). Signing out now will permanently erase unsynced local data on this device.':
          'No se pudo completar la sincronización (Modo sin conexión o sin red). Si cierras sesión ahora se borrarán permanentemente los datos locales sin sincronizar.',
      'Sign out & erase local data': 'Cerrar sesión y borrar datos locales',
      'Delete account & data?': '¿Eliminar cuenta y datos?',
      'This action is irreversible. All your data, activities, training plans, and settings will be permanently deleted.':
          'Esta acción es irreversible. Todos tus datos, actividades, planes y ajustes se eliminarán permanentemente.',
      'DELETE EVERYTHING': 'ELIMINAR TODO',
      'Confirm your identity to permanently delete your account':
          'Confirma tu identidad para eliminar la cuenta permanentemente',
      'unknown error': 'error desconocido',
      'Cloud data deletion failed': 'Error al eliminar datos en la nube',
      'Could not permanently delete remote data ({reason}). Local data was kept so you do not lose access without complete removal. Check your connection and try again.':
          'No se pudieron eliminar los datos remotos ({reason}). Se conservaron los datos locales para no perder acceso sin un borrado completo. Comprueba tu conexión e inténtalo de nuevo.',
      'Your account and data have been permanently deleted.':
          'Tu cuenta y datos han sido eliminados permanentemente.',
      'Deletion error: {error}': 'Error al eliminar: {error}',
      'Could not read the selected file.':
          'No se pudo leer el archivo seleccionado.',
      'Restore data from backup?': '¿Restaurar datos desde copia?',
      'Profile: {name}': 'Perfil: {name}',
      'Workouts: {count}': 'Entrenamientos: {count}',
      'Equipment (shoes): {count}': 'Equipo (zapatillas): {count}',
      'Nutrition & goals: {count}': 'Nutrición y objetivos: {count}',
      'GDPR consents: {count}': 'Consentimientos RGPD: {count}',
      'Existing data will be kept — only missing records will be added.':
          'Se conservarán los datos actuales — solo se añadirán los registros que falten.',
      ' (skipped duplicates: {count})': ' (duplicados omitidos: {count})',
      'Restored: {sessions} workouts, {equipment} equipment, {nutrition} nutrition{duplicates}':
          'Restaurado: {sessions} entrenamientos, {equipment} equipo, {nutrition} nutrición{duplicates}',
      'Confirm your identity to export sensitive data':
          'Confirma tu identidad para exportar datos sensibles',
      'Export of personal data under GDPR Article 20 (Right to data portability).':
          'Exportación de datos personales según el art. 20 del RGPD (Portabilidad).',
      'Data export error: {error}': 'Error al exportar datos: {error}',
      'Privacy & Data': 'Privacidad y Datos',
      'Data processing consent': 'Consentimiento de tratamiento de datos',
      'Activity tracking': 'Seguimiento de actividad',
      'GPS routes, distance, pace — required for core app features':
          'Rutas GPS, distancia, ritmo — necesario para funciones básicas',
      'Health metrics': 'Métricas de salud',
      'Heart rate, HRV, sleep and steps from Apple Health':
          'Pulso, VFC, sueño y pasos de Apple Health',
      'Heart rate, HRV, sleep and steps from Health Connect':
          'Pulso, VFC, sueño y pasos de Health Connect',
      'Meals, barcode scans, daily intake':
          'Comidas, códigos de barras, ingesta diaria',
      'Sensitive health data': 'Datos sensibles de salud',
      'Body weight, menstrual cycle, biomarkers':
          'Peso corporal, ciclo menstrual, biomarcadores',
      'AI personalization': 'Personalización con IA',
      'Behavioral data for AI training coach': 'Datos para el entrenador de IA',
      'Analytics': 'Analítica',
      'Anonymous feature usage data (no PII)':
          'Uso anónimo de funciones (sin PII)',
      'GDPR Rights': 'Derechos RGPD',
      'Export my data': 'Exportar mis datos',
      'Download a JSON file with your activities, nutrition, goals, and profile (Art. 20)':
          'Descargar un archivo JSON con tus actividades, nutrición, metas y perfil (art. 20)',
      'Restoring backup...': 'Restaurando copia...',
      'Restore data from backup': 'Restaurar datos desde copia',
      'Upload a JSON backup to restore missing workouts, goals, and gear':
          'Subir una copia JSON para restaurar entrenamientos, metas y equipo',
      'Delete account & all data': 'Eliminar cuenta y todos los datos',
      'Irreversible — immediately deletes everything (GDPR Art. 17)':
          'Irreversible — elimina todo al instante (art. 17 RGPD)',
      'You have been signed out.': 'Has cerrado sesión correctamente.',
      'Cloud sync completed successfully.':
          'Sincronización en la nube completada.',
      'Backup skipped: {reason}': 'Copia omitida: {reason}',
      'no changes': 'sin cambios',
      'Restore data from cloud?': '¿Restaurar datos desde la nube?',
      'Downloads your synced profile, training plans, and settings from cloud backup. Device-only encrypted workouts, GPS routes, and health/nutrition logs are not included.':
          'Descarga tu perfil, planes de entrenamiento y ajustes sincronizados desde la nube. Los entrenamientos, rutas GPS y registros de salud o nutrición cifrados solo en el dispositivo no están incluidos.',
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
      'Google account': 'Cuenta de Google',
      'Backup error': 'Error de copia',
      'Sync pending': 'Sync pendiente',
      'Backup active': 'Copia activa',
      'Cloud unavailable': 'Nube no disponible',
      '[Vacation: -30% volume]': '[Vacaciones: -30 % de volumen]',
      '[Taper: pre-race freshness]': '[Taper: frescura precompetición]',
      'Rest': 'Descanso',
      '+60 g complex carbs before training.':
          '+60 g de carbohidratos complejos antes de entrenar.',
      'Heavy legs from strength training ({pct}%)':
          'Piernas cargadas del gimnasio ({pct} %)',
      "Swap today's {workout} for a 35–45 min easy Z2 jog and move quality to tomorrow.":
          'Cambia {workout} de hoy por 35–45 min de trote suave Z2 y mueve la calidad a mañana.',
      'Prioritize 2.1 g/kg protein and magnesium for recovery.':
          'Prioriza 2,1 g/kg de proteína y magnesio para recuperarte.',
      'Low morning readiness ({score}%)': 'Readiness matutina baja ({score} %)',
      "HRV and sleep indicate fatigue — lower today's intensity to easy Z2.":
          'La VFC y el sueño indican fatiga — baja la intensidad de hoy a Z2 suave.',
      'Focus on electrolyte hydration and an early bedtime.':
          'Céntrate en hidratación con electrolitos y dormir temprano.',
      'Green wave ({score}% readiness)': 'Onda verde ({score} % de readiness)',
      'Legs are fresh and recovery is peak — ideal day for target paces or a PR.':
          'Las piernas están frescas y la recuperación es óptima — día ideal para ritmos objetivo o marca personal.',
      'Top up fast carbs 60–90 min before your session.':
          'Toma carbohidratos rápidos 60–90 min antes de entrenar.',
      'Plan is running on optimal track': 'El plan avanza de forma óptima',
      'Strength load, sleep, and energy intake are in balance.':
          'La carga de fuerza, el sueño y la energía están equilibrados.',
      "Standard sports macros matched to today's workout.":
          'Macros deportivos estándar según el entreno de hoy.',
      'Cancel wager & refund XP': 'Cancelar apuesta y recuperar XP',
      'SOLO WEEKLY TARGET': 'OBJETIVO SEMANAL EN SOLITARIO',
      'DIVISION STANDINGS ({count} RUNNERS)':
          'CLASIFICACIÓN ({count} CORREDORES)',
      'Earn {xp} XP to promote': 'Consigue {xp} XP para ascender',
      'TOP 5 promote': 'TOP 5 ascienden',
      'CONNECTED': 'CONECTADO',
      'NOT CONNECTED': 'NO CONECTADO',
      'Paired': 'Emparejado',
      'Export .FIT': 'Exportar .FIT',
      'WATCHES & WEARABLES': 'RELOJES Y WEARABLES',
      "Today's open run": 'Carrera libre de hoy',
      'Export pace and zones to watch': 'Exportar ritmo y zonas al reloj',
      'Cloud sync is not configured in this build.':
          'La sincronización en la nube no está configurada en esta compilación.',
      'Profile, plans, and settings are encrypted in the cloud. Workouts, GPS routes, and health/nutrition logs stay device-only.':
          'El perfil, los planes y los ajustes se cifran en la nube. Los entrenamientos, rutas GPS y registros de salud/nutrición permanecen solo en el dispositivo.',
      'Upload profile, plans, and settings to cloud':
          'Subir perfil, planes y ajustes a la nube',
      'Download profile, plans, and settings from cloud':
          'Descargar perfil, planes y ajustes de la nube',
      'Sign in to sync your profile, training plans, and settings. Workouts, GPS routes, and health/nutrition logs remain device-only.':
          'Inicia sesión para sincronizar tu perfil, planes y ajustes. Los entrenamientos, rutas GPS y registros de salud/nutrición permanecen solo en el dispositivo.',
      'Sign in with Google or Apple to keep your athlete profile, plans, and preferences synced across devices.':
          'Inicia sesión con Google o Apple para mantener tu perfil de atleta, planes y preferencias sincronizados entre dispositivos.',
      'Sync now': 'Sincronizar ahora',
      'Restore from backup': 'Restaurar desde copia',
      'Cloud backup details': 'Detalles de la copia en la nube',
      'View': 'Ver',
      'Delete account and personal data': 'Eliminar cuenta y datos personales',
      'Irreversible deletion of account and all data under Apple & GDPR rules':
          'Eliminación irreversible de la cuenta y todos los datos según Apple y RGPD',
      'CLOUD BACKUP & SYNC': 'COPIA Y SINCRONIZACIÓN EN LA NUBE',
      'Back up your athlete profile': 'Respalda tu perfil de atleta',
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
      'PLUS MEMBERSHIP ACTIVE': 'MEMBRESÍA PLUS ACTIVA',
      'RUNCYRA PLUS': 'RUNCYRA PLUS',
      'Ad-free experience & 2x XP boost active':
          'Experiencia sin anuncios y doble XP activos',
      'Upgrade to PRO or ELITE for boutique discounts and recurring rewards.':
          'Actualiza a PRO o ELITE para descuentos en la boutique y recompensas periódicas.',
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
      'BIOMETRICS': 'BIOMETRÍA',
      'RECOVERY': 'RECUPERACIÓN',
      'SPEED': 'VELOCIDAD',
      'WEIGHT': 'PESO',
      'Speed: {speed}': 'Velocidad: {speed}',
      'Endurance': 'Resistencia',
      'Strength': 'Fuerza',
      'Technique': 'Técnica',
      'Mental': 'Mental',
      'Energy': 'Energía',
      'Morale': 'Moral',
      'RACE': 'CARRERA',
      'Calendar': 'Calendario',
      'Sponsor': 'Patrocinador',
      'Achievements': 'Logros',
      'Daily Challenges': 'Desafíos diarios',
      '1st': '1.º',
      '2nd': '2.º',
      '3rd': '3.º',
      'Sprint Intervals': 'Series de velocidad',
      'Tempo Run': 'Carrera continua a ritmo',
      'Weights & Gym': 'Pesas y gimnasio',
      'Technique Drills': 'Ejercicios de técnica',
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
      '110m Hurdles': '110m vallas',
      'Discus Throw': 'Lanzamiento de disco',
      'Pole Vault': 'Salto con pértiga',
      'Javelin Throw': 'Lanzamiento de jabalina',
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
      'Elevation Gain': 'Desnivel positivo',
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
      'No achievements found': 'No se encontraron logros',
      'Race and complete training sessions to unlock honors and awards.':
          'Compite y completa entrenamientos para desbloquear honores y premios.',
      'Guild Fortress': 'Fortaleza del gremio',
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
      'Points Table': 'Tabla de puntos',
      'Diamond League Champion': 'Campeón de la Diamond League',
      'Congratulations! You won the Diamond Trophy.':
          '¡Felicidades! Has ganado el Trofeo de Diamante.',
      'Finish: {place} ({pts} pts, {prize})':
          'Meta: {place} ({pts} pts, {prize})',
      'Hra': 'Juego',
      'Active': 'Activo',
      'Manage': 'Gestionar',
      'Activate': 'Activar',
      'Restore': 'Restaurar',
      'Free Tier': 'Plan gratuito',
      'Personal Bests': 'Marcas personales',
      'Equipment & Shoes': 'Equipamiento y zapatillas',
      'Settings & Integrations': 'Ajustes e integraciones',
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
      'GUIDE & COMPLIANCE': 'GUÍA Y CUMPLIMIENTO',
      'Language change applies immediately across the app and training plan.':
          'El cambio de idioma se aplica inmediatamente en toda la app y el plan de entrenamiento.',
      'You can change or cancel your subscription anytime in your Apple ID settings.':
          'Puedes cambiar o cancelar tu suscripción en cualquier momento en los ajustes de tu Apple ID.',
      'You can change or cancel your subscription anytime in your Google Play account settings.':
          'Puedes cambiar o cancelar tu suscripción en cualquier momento en los ajustes de tu cuenta de Google Play.',
      'Subscription unlocks full biomechanics, 3D stadium, and unlimited AI coach.':
          'La suscripción desbloquea biomecánica completa, estadio 3D y entrenador IA ilimitado.',
      'Full Offline Mode': 'Modo sin conexión completo',
      'Verify device again': 'Verificar dispositivo de nuevo',
      'Your session expired. Verify your identity to unlock.':
          'Tu sesión caducó. Verifica tu identidad para desbloquear.',
      'Sign-out failed. Check your connection and try again.':
          'No se pudo cerrar sesión. Comprueba tu conexión e inténtalo de nuevo.',
      'Too many failed attempts. Try again in {seconds} s.':
          'Demasiados intentos fallidos. Inténtalo de nuevo en {seconds} s.',
      'Locked ({seconds} s)': 'Bloqueado ({seconds} s)',
      'Unlock app': 'Desbloquear app',
      'Show password': 'Mostrar contraseña',
      'Hide password': 'Ocultar contraseña',
      'Clear text': 'Borrar texto',
      'athlete profile updated': 'perfil del atleta actualizado',
      'Set your athlete profile, realistic capacity, and exact weekly windows so the coach can build a tailored plan automatically.':
          'Configura tu perfil de atleta, capacidad realista y ventanas semanales para que el entrenador cree un plan a medida.',
      'First tell the coach who you are, how much you can handle, and when you can actually train. The rest is calculated for you.':
          'Primero indica al entrenador quién eres, cuánto puedes asumir y cuándo puedes entrenar. El resto se calcula automáticamente.',
      '{count} active days': '{count} días activos',
      'Pick only the essentials. The coach will derive the right planning style from them.':
          'Elige solo lo esencial. El entrenador deducirá el estilo de planificación adecuado.',
      'Running is the main focus of the plan':
          'Correr es el eje principal del plan',
      'Cycling is the main focus of the plan':
          'El ciclismo es el eje principal del plan',
      'Combination of running and cycling': 'Combinación de carrera y ciclismo',
      'Check only what is truly a priority right now. The coach will adapt workout types accordingly.':
          'Marca solo lo que realmente es prioritario ahora. El entrenador adaptará los tipos de sesión.',
      'Reality matters most here. The more accurate your input, the better your sessions.':
          'Aquí lo más importante es el realismo. Cuanto más precisos sean tus datos, mejores serán las sesiones.',
      'Set to 0 if you do not want to plan running right now.':
          'Pon 0 si no quieres planificar carrera ahora.',
      'Set to 0 if you do not want cycling in your plan.':
          'Pon 0 si no quieres incluir ciclismo en tu plan.',
      'What you can safely handle right now.':
          'Lo que puedes asumir con seguridad ahora.',
      'Current safe long ride distance.':
          'Distancia segura actual para salida larga.',
      'Select only realistic windows. Each selected window is one specific coach session slot.':
          'Selecciona solo ventanas realistas. Cada ventana elegida es un espacio concreto del plan.',
      '{count} planned session slots': '{count} sesiones planificadas',
      'The coach fills every selected slot with a specific workout for that part of the day.':
          'El entrenador llena cada espacio con una sesión específica para ese momento del día.',
      'Configure the factors that most affect safety and quality in the final days before your goal.':
          'Configura los factores que más afectan a la seguridad y calidad en los días previos a tu objetivo.',
      'The coach will be more conservative with progression, doubles, and workout substitutions.':
          'El entrenador será más conservador con la progresión, dobles sesiones y sustituciones.',
      'No race day set yet.': 'Aún no hay día de carrera configurado.',
      'The coach uses this to dial in your taper, final pre-race days, warm-up, and race-day script.':
          'El entrenador usa esto para ajustar el taper, los días previos, el calentamiento y el guion de carrera.',
      'Plan a route with AI or explore the territory map.':
          'Planifica una ruta con IA o explora el mapa de territorios.',
      'Once generated, the coach schedules today and the next 6 days based on your slots, goal, and activity history.':
          'Al generarlo, el entrenador programa hoy y los próximos 6 días según tus espacios, objetivo e historial.',
      'Easy run': 'Carrera suave',
      'Recovery run': 'Carrera de recuperación',
      'Tempo run': 'Carrera de tempo',
      'Long run': 'Tirada larga',
      'Interval training': 'Entrenamiento por intervalos',
      'Strength training': 'Entrenamiento de fuerza',
      'Endurance ride': 'Salida de resistencia',
      'Z1–Z2 · Easy endurance': 'Z1–Z2 · Resistencia suave',
      'Easy endurance': 'Resistencia suave',
      'Moderate aerobic': 'Aeróbico moderado',
      'Threshold pace': 'Ritmo de umbral',
      'High intensity': 'Alta intensidad',
      'Recovery phase': 'Fase de recuperación',
      'Base phase': 'Fase de base',
      'Build phase': 'Fase de construcción',
      'Peak phase': 'Fase pico',
      'Taper phase': 'Fase de afinamiento',
      'Race phase': 'Fase de carrera',
      'Transition phase': 'Fase de transición',
      'Running': 'Carrera',
      'Run + Bike': 'Carrera + Bici',
      'First 5K': 'Primeros 5K',
      'Faster 5K': '5K más rápido',
      'Faster 10K': '10K más rápido',
      'Half marathon': 'Media maratón',
      'Ultra distance': 'Ultradistancia',
      'Cycling base': 'Base de ciclismo',
      'Climbing block': 'Bloque de subida',
      'Return to sport': 'Vuelta al deporte',
      'Conservative': 'Conservador',
      'Polarized': 'Polarizado',
      'Pyramidal': 'Piramidal',
      'Threshold': 'Umbral',
      'ACTIVITY': 'ACTIVIDAD',
      'Add Session Manually': 'Añadir sesión manualmente',
      'Alert when running ahead or behind target pace':
          'Avisa si vas por delante o detrás del ritmo objetivo',
      'Announce split time and pace delta each km':
          'Anuncia el parcial y la diferencia de ritmo cada km',
      'Apple account connected. Please complete your profile to continue.':
          'Cuenta de Apple conectada. Completa tu perfil para continuar.',
      'Athlete name': 'Nombre del atleta',
      'Choose the app language': 'Elige el idioma de la app',
      'Choose your preferred language': 'Elige tu idioma preferido',
      'Clear route': 'Borrar ruta',
      'Day': 'Día',
      'Delete Training Session?': '¿Eliminar sesión de entrenamiento?',
      'Discipline': 'Disciplina',
      'Easy recovery run Z1': 'Carrera suave de recuperación Z1',
      'Edit Session': 'Editar sesión',
      'Follow App Language': 'Seguir idioma de la app',
      'Garmin sync failed: {error}': 'Error al sincronizar Garmin: {error}',
      'Garmin synced: {count} activities':
          'Garmin sincronizado: {count} actividades',
      'Google account connected. Please complete your profile to continue.':
          'Cuenta de Google conectada. Completa tu perfil para continuar.',
      'Import File (GPX, FIT, TCX)': 'Importar archivo (GPX, FIT, TCX)',
      'Intake Calculator': 'Calculadora de ingesta',
      'Kilometer Split Cues': 'Avisos de parciales por km',
      'LIVE VOICE COACH': 'ENTRENADOR DE VOZ EN VIVO',
      'Last synced {time}': 'Última sincronización {time}',
      'Location (optional)': 'Ubicación (opcional)',
      'Maps and loops for today\'s run':
          'Mapas y circuitos para la carrera de hoy',
      'Month': 'Mes',
      'Name': 'Nombre',
      'Not synced yet': 'Aún no sincronizado',
      'On today\'s schedule': 'En el plan de hoy',
      'Pace Correction Cues': 'Avisos de corrección de ritmo',
      'Post-Session Story': 'Historia post-sesión',
      'Record Live GPS Activity': 'Grabar actividad GPS en vivo',
      'Select a voice language or follow app language':
          'Elige un idioma de voz o sigue el de la app',
      'Share Story': 'Compartir historia',
      'Speak pacing and interval cues during workouts':
          'Indica ritmo e intervalos durante el entrenamiento',
      'Sports Intelligence Reports': 'Informes de inteligencia deportiva',
      'Steady endurance run Z2': 'Carrera de resistencia constante Z2',
      'Strava authorization': 'Autorización de Strava',
      'Strava sync failed: {error}': 'Error al sincronizar Strava: {error}',
      'Streaks & Meaning': 'Rachas y propósito',
      'Syncing': 'Sincronizando',
      'Syncing Apple Watch': 'Sincronizando Apple Watch',
      'TTS voice and spoken coaching cues': 'Voz TTS e indicaciones habladas',
      'Tempo run Z3–Z4': 'Carrera de tempo Z3–Z4',
      'Test': 'Probar',
      'Today\'s workout saved as an easy recovery jog.':
          'Entrenamiento de hoy guardado como trote suave de recuperación.',
      'Unable to start recording.': 'No se puede iniciar la grabación.',
      'Updating Garmin connection': 'Actualizando conexión con Garmin',
      'Updating Health connection': 'Actualizando conexión con Salud',
      'Updating Strava connection': 'Actualizando conexión con Strava',
      'Voice Coach': 'Entrenador de voz',
      'Voice Coach Language': 'Idioma del entrenador de voz',
      'Week': 'Semana',
      'Workout Details': 'Detalles del entrenamiento',
      '{service} sync failed: {error}':
          'Error al sincronizar {service}: {error}',
      '{service} synced': '{service} sincronizado',
      'Reduce motion': 'Reducir movimiento',
      'Minimize animations and blinking indicators across the app':
          'Minimiza animaciones e indicadores parpadeantes en toda la app',
      'Pause live updates': 'Pausar actualizaciones en vivo',
      'Pause auto-refreshing feeds and live telemetry timers':
          'Pausa los paneles autoactualizables y los temporizadores de telemetría en vivo',
      'Pause auto-refresh': 'Pausar actualización automática',
      'Resume auto-refresh': 'Reanudar actualización automática',
      'Zoom in': 'Acercar',
      'Zoom out': 'Alejar',
      'Add friend': 'Añadir amigo',
      'Scan athlete QR code': 'Escanear código QR del atleta',
      'Back to today': 'Volver a hoy',
      'Territory details': 'Detalles del territorio',
      'Breathing massage stroke': 'Trazo de masaje respiratorio',
      'Toggle flashlight': 'Alternar linterna',
      'Customize widgets': 'Personalizar widgets',
      'Sync queue': 'Cola de sincronización',
      'All changes synced': 'Todos los cambios sincronizados',
      'Cloud & Online Mode': 'Modo nube y en línea',
      'Development Online Mode': 'Modo de desarrollo en línea',
      'Stand-alone mobile operation without cloud':
          'Funcionamiento móvil independiente sin nube',
      'Online cloud sync enabled': 'Sincronización en la nube activada',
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
      'Automatic run sync': 'Sincronización automática de carreras',
      'Activities, heart rate, and sleep':
          'Actividades, frecuencia cardíaca y sueño',
      'App version': 'Versión de la app',
      'Privacy & Data (GDPR)': 'Privacidad y datos (RGPD)',
      'Garmin Connect Authorization': 'Autorización de Garmin Connect',
      '1. Click "Authorize" in the opened Garmin window.':
          '1. Haz clic en "Authorize" en la ventana abierta de Garmin.',
      '2. Wait for redirect back to the app.':
          '2. Espera la redirección de vuelta a la aplicación.',
      '3. Connection will complete automatically.':
          '3. La conexión se completará automáticamente.',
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
      'Not set': 'No configurado',
      'Refreshing...': 'Actualizando...',
      'Refresh': 'Actualizar',
      'Refreshed': 'Actualizado',
      'Technical view': 'Vista técnica',
      'Exercise category filter': 'Filtro de categoría de ejercicios',
      'Refresh diagnostics': 'Actualizar diagnóstico',
      'Disconnected from Strava': 'Desconectado de Strava',
      'Failed to connect to Strava': 'Error al conectar con Strava',
      'Běh': 'Carrera',
      'Kolo': 'Ciclismo',
      'Sdílet': 'Compartir',
      'Uložit PNG': 'Guardar PNG',
      'Vše': 'Todo',
      'Privacy Policy': 'Política de privacidad',
      'Terms of Service': 'Términos de servicio',
      'OK': 'OK',
      'Disconnect Strava?': '¿Desconectar Strava?',
      'This will stop syncing activities from Strava. Your existing synced activities will remain in the app.':
          'Esto detendrá la sincronización de actividades desde Strava. Tus actividades ya sincronizadas permanecerán en la app.',
      'Could not launch URL': 'No se pudo abrir la URL',
      'Strava': 'Strava',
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
      'Fuel': 'Nutrición',
      'Recovery': 'Recuperación',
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
      'Perfect Exchange!': '¡Entrega perfecta!',
      'Good Exchange': 'Buena entrega',
      'Poor Exchange': 'Entrega floja',
      'Baton Dropped!': '¡Testigo caído!',
      'Disqualified!': '¡Descalificado!',
      'Dismiss': 'Cerrar',
      'Rival Teams': 'Equipos rivales',
      'Exchanges': 'Entregas',
      'Baton pass minigame': 'Minijuego de entrega del testigo',
      'Current Event': 'Prueba actual',
      'Foul!': '¡Nulo!',
      'Perfect Attempt!': '¡Intento perfecto!',
      'Good Attempt': 'Buen intento',
      'Poor Attempt': 'Intento discreto',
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
      'Card Theme': 'Tema de la tarjeta',
      'Classic': 'Clásico',
      'Cyberpunk': 'Cyberpunk',
      'Dark Neon': 'Neón oscuro',
      'Minimalist': 'Minimalista',
      'Shoe rotation stats': 'Estadísticas de rotación de zapatillas',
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
      'Settings & Connected Services': 'Ajustes y servicios conectados',
      '{years} yrs': '{years} años',
      'Change profile photo': 'Cambiar foto de perfil',
      'Edit name': 'Editar nombre',
      'Profile settings': 'Ajustes del perfil',
      'Followers': 'Seguidores',
      'Search settings...': 'Buscar en ajustes...',
      'Clear filter': 'Limpiar filtro',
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
      'AVG PACE': 'RITMO MEDIO',
      'Active guided route {name}': 'Ruta guiada activa {name}',
      'Activity': 'Actividad',
      'Auto-Pause active — waiting for movement':
          'Auto-Pausa activa — esperando movimiento',
      'CADENCE': 'CADENCIA',
      'ELEVATION': 'DESNIVEL',
      'Elliptical': 'Elíptica',
      'Football': 'Fútbol',
      'HEART RATE': 'FRECUENCIA CARDÍACA',
      'Hide map': 'Ocultar mapa',
      'Hike': 'Senderismo',
      'Hold to finish': 'Mantener para finalizar',
      'Live Beacon requires an active backend and internet connection.':
          'Live Beacon requiere conexión activa al backend e internet.',
      'Mountain Bike': 'Bicicleta de montaña',
      'Movement resumed — tracking continues':
          'Movimiento reanudado — continúa el registro',
      'No gear selected': 'Sin equipamiento seleccionado',
      'PACE': 'RITMO',
      '{dist} left in interval': 'Quedan {dist} en el intervalo',
      '{dist} remaining!': '¡Quedan {dist}!',
      'Resumed unfinished workout ({dist}). Tap Resume.':
          'Entrenamiento inacabado reanudado ({dist}). Toca Reanudar.',
      'Off route ({dist}). Return to line.':
          'Fuera de ruta ({dist}). Vuelve a la línea.',
      'Rep {index}/{total}': 'Serie {index}/{total}',
      'Ride': 'Ciclismo',
      'Rowing': 'Remo',
      'Run': 'Carrera',
      'Select active shoes or bike for recording':
          'Seleccionar zapatillas o bici para grabar',
      'Select interval workout': 'Seleccionar entrenamiento por intervalos',
      'Select saved route or import GPX':
          'Seleccionar ruta guardada o importar GPX',
      'Show map': 'Mostrar mapa',
      'Skating': 'Patinaje',
      'Skiing': 'Esquí',
      'Snowboarding': 'Snowboard',
      'Strength Training': 'Entrenamiento de fuerza',
      'Swim': 'Natación',
      'Switch map to dark mode': 'Cambiar mapa a modo oscuro',
      'Switch map to light mode': 'Cambiar mapa a modo claro',
      'TIME': 'TIEMPO',
      'Trail Run': 'Trail running',
      'Voice AI coach disabled': 'Entrenador de voz IA desactivado',
      'Voice AI coach enabled (splits & pace cues)':
          'Entrenador de voz IA activado (parciales y ritmo)',
      'Walk': 'Caminata',
      'Warning, you are off the planned route!':
          '¡Atención, te saliste de la ruta planificada!',
      'Workout': 'Entrenamiento',
      'Workout options': 'Opciones del entrenamiento',
      'Yoga': 'Yoga',
      '{count} splits': '{count} parciales',
      'Add all ({count})': 'Añadir todo ({count})',
      'Amount': 'Cantidad',
      'Camera is unavailable or missing permission.':
          'La cámara no está disponible o falta el permiso.',
      'Camera unavailable: {error}': 'Cámara no disponible: {error}',
      'Carbs': 'Carbohidratos',
      'Clear search': 'Borrar búsqueda',
      'Cookbook': 'Recetario',
      'Could not recognize the food — try e.g. "2 eggs, oats, banana".':
          'No se reconoció el alimento — prueba p. ej. "2 huevos, avena, plátano".',
      'Custom': 'Personalizado',
      'Default dose': 'Dosis predeterminada',
      'Default drink size': 'Tamaño de bebida predeterminado',
      'Dose': 'Dosis',
      'Enter a valid numeric EAN/UPC code.':
          'Introduce un código EAN/UPC numérico válido.',
      'Enter barcode manually': 'Introducir código de barras manualmente',
      'This field is required.': 'Este campo es obligatorio.',
      'Endurance & running system': 'Sistema de resistencia y carrera',
      'Personalized training, heart rate zone analysis, and recovery tracking.':
          'Entrenamiento personalizado, análisis de zonas cardíacas y seguimiento de recuperación.',
      'Cloud backup restored!': '¡Copia de seguridad en la nube restaurada!',
      'Apple User': 'Usuario de Apple',
      'Google User': 'Usuario de Google',
      'Already have a RUNCYRA account?': '¿Ya tienes una cuenta de RUNCYRA?',
      'Sign in with Google or Apple to restore your data or create a new profile.':
          'Inicia sesión con Google o Apple para restaurar tus datos o crear un nuevo perfil.',
      'By continuing, you agree to the ': 'Al continuar, aceptas la ',
      ' and ': ' y los ',
      'Error loading profile: {error}': 'Error al cargar el perfil: {error}',
      'Active rest, sleep, and recovery':
          'Descanso activo, sueño y recuperación',
      'Standard training plan restored.':
          'Plan de entrenamiento estándar restaurado.',
      'Mode "{mode}" activated.': 'Modo "{mode}" activado.',
      'Plan target paces sped up by {delta} {unit}.':
          'Ritmos objetivo acelerados en {delta} {unit}.',
      'Plan target paces slowed down by {delta} {unit}.':
          'Ritmos objetivo reducidos en {delta} {unit}.',
      'No race': 'Sin carrera',
      'Add another': 'Añadir otro',
      'Fat': 'Grasas',
      'Favorites': 'Favoritos',
      'Hide technical details': 'Ocultar detalles técnicos',
      'Library': 'Biblioteca',
      'Library is empty for this category.':
          'La biblioteca está vacía para esta categoría.',
      'Library quick-add': 'Añadido rápido de biblioteca',
      'Lookup': 'Buscar',
      'Meal slot': 'Comida',
      'No favorites saved yet.': 'Aún no hay favoritos guardados.',
      'Open fitness cookbook': 'Abrir recetario fitness',
      'Photo captured — dictate or type the ingredients (e.g. "chicken breast, rice, avocado").':
          'Foto capturada — dicta o escribe los ingredientes (p. ej. "pechuga de pollo, arroz, aguacate").',
      'Photograph a meal or label': 'Fotografiar una comida o etiqueta',
      'Point the camera at a barcode': 'Apunta la cámara al código de barras',
      'Protein': 'Proteína',
      'Quick AI meal log': 'Registro rápido con IA',
      'Recent': 'Recientes',
      'Recipe': 'Receta',
      'Recipe template • quick-log ready': 'Plantilla de receta • lista',
      'Recognize': 'Reconocer',
      'Report issue': 'Informar problema',
      'Report submitted successfully. Thank you!':
          'Informe enviado correctamente. ¡Gracias!',
      'Review recognized ingredients and add them in one tap':
          'Revisa los ingredientes reconocidos y añádelos con un toque',
      'Scan': 'Escanear',
      'Search': 'Buscar',
      'Section temporarily unavailable': 'Sección temporalmente no disponible',
      'Sent': 'Enviado',
      'Show technical details': 'Mostrar detalles técnicos',
      'Text recognition failed — type or dictate the ingredients manually.':
          'Falló el reconocimiento de texto — escribe o dicta los ingredientes manualmente.',
      'This section encountered an unexpected issue.':
          'Esta sección encontró un problema inesperado.',
      'Timing': 'Momento',
      'Turn off flashlight': 'Apagar linterna',
      'Turn on flashlight': 'Encender linterna',
      'Voice meal entry': 'Entrada por voz de comida',
      'Volume': 'Volumen',
      'e.g. "3 eggs, 2 slices of bread and a banana"...':
          'p. ej. "3 huevos, 2 rebanadas de pan y un plátano"...',
      'e.g. 8594001234567': 'p. ej. 8594001234567',
      'A clean coach-picked session for this week.':
          'Una sesión clara elegida por el entrenador para esta semana.',
      'Analysis': 'Análisis',
      'Apply': 'Aplicar',
      'Athlete behavior': 'Comportamiento del atleta',
      'Coach focus': 'Enfoque del entrenador',
      'Coach horizon exported into the training calendar.':
          'Horizonte del entrenador exportado al calendario.',
      'Coach week exported into the training calendar.':
          'Semana del entrenador exportada al calendario.',
      'Decision engine': 'Motor de decisiones',
      'FRI': 'VIE',
      'Generate coach week': 'Generar semana con entrenador',
      'MON': 'LUN',
      'Model: {model} · Readiness {score}/100':
          'Modelo: {model} · Preparación {score}/100',
      'Outlook': 'Previsión',
      'Performance room': 'Sala de rendimiento',
      'Plan a route on the map and save it for live navigation':
          'Planifica una ruta en el mapa y guárdala para navegación en vivo',
      'Plan mode': 'Modo de plan',
      'Readiness cockpit': 'Panel de preparación',
      'Route planning & maps': 'Rutas y mapas',
      'Run / week': 'Carrera / semana',
      'SAT': 'SÁB',
      'SUN': 'DOM',
      'Sharpen readiness': 'Afinar preparación',
      'Show active territory and captured segments':
          'Mostrar territorio activo y segmentos conquistados',
      'Signal intelligence': 'Inteligencia de señales',
      'Sync to calendar': 'Sincronizar con calendario',
      'Synced': 'Sincronizado',
      'THU': 'JUE',
      'TUE': 'MAR',
      'Update readiness': 'Actualizar preparación',
      'WED': 'MIÉ',
      'Week control': 'Control semanal',
      'Weekly overview': 'Resumen semanal',
      '{count} days': '{count} días',
      'NOTIFICATIONS & REMINDERS': 'NOTIFICACIONES Y RECORDATORIOS',
      'Manage permission status, reminder categories, daily training time, and quiet hours.':
          'Gestiona permisos del sistema, categorías de recordatorios, hora diaria y horas de silencio.',
      'System Permissions': 'Permisos del sistema',
      'Allowed by the OS for alerts and reminders':
          'Permitido por el sistema para alertas y recordatorios',
      'Tap to enable notifications in system settings':
          'Toca para activar las notificaciones en los ajustes del sistema',
      'Allowed': 'Permitido',
      'Not allowed': 'No permitido',
      'Notifications enabled': 'Notificaciones activadas',
      'Notifications remain disabled in system settings.':
          'Las notificaciones siguen desactivadas en los ajustes del sistema.',
      'Training Reminders': 'Recordatorios de entrenamiento',
      'Daily prompt for your planned workout':
          'Aviso diario para tu entrenamiento planificado',
      'AI Plan Adaptations': 'Ajustes del plan con IA',
      'Alerts when your coach adjusts the schedule':
          'Alertas cuando tu entrenador ajusta el horario',
      'Weekly Summary': 'Resumen semanal',
      'Sunday evening performance recap':
          'Resumen de rendimiento del domingo por la noche',
      'Cycle Reminders': 'Recordatorios del ciclo',
      'Phase-aware load and recovery guidance':
          'Guía de carga y recuperación según la fase',
      'Reminder when new daily challenges reset':
          'Recordatorio cuando se reinician los retos diarios',
      'Reminder Time': 'Hora del recordatorio',
      'Default time for daily workout reminders':
          'Hora predeterminada para los recordatorios diarios',
      'Quiet Hours': 'Horas de silencio',
      'Defer reminders scheduled during rest hours':
          'Pospone los recordatorios programados en horas de descanso',
      'Quiet Hours Window': 'Horario de silencio',
      'Quiet Hours Start': 'Inicio del silencio',
      'Quiet Hours End': 'Fin del silencio',
      'Tap to change start and end hours':
          'Toca para cambiar la hora de inicio y fin',
      'Move': 'Mover',
      'Workout moved': 'Entrenamiento movido',
      'Workouts swapped': 'Entrenamientos intercambiados',
      'Upgrade plan': 'Mejorar plan',
      'Store unavailable. Please try again later.':
          'La tienda no está disponible en este momento. Inténtalo más tarde.',
      'Could not load store prices.':
          'No se pudieron cargar los precios de la tienda.',
      'Workout skipped': 'Entrenamiento omitido',
      'Planned': 'Planificado',
      'Distance (km)': 'Distancia (km)',
      'Distance (mi)': 'Distancia (mi)',
      'Average Pace (min/km)': 'Ritmo medio (min/km)',
      'Average Pace (min/mi)': 'Ritmo medio (min/mi)',
      'Elevation Gain (m)': 'Desnivel positivo (m)',
      'Elevation Gain (ft)': 'Desnivel positivo (ft)',
      'Loading': 'Cargando',
      'Skip to main content': 'Saltar al contenido principal',
      'Skip to training content': 'Saltar al contenido de entrenamiento',
      'Primary navigation': 'Navegación principal',
      'Section navigation': 'Navegación de secciones',
      'Main content': 'Contenido principal',
      'Context menu': 'Menú contextual',
      'Assign race talent slot': 'Asignar ranura de talento de carrera',
      'Halo blur': 'Desenfoque de halo',
      'Glass opacity': 'Opacidad del cristal',
      'Metric font size': 'Tamaño de fuente de métrica',
      'Training sections': 'Secciones de entrenamiento',
      'Open Terms of Service': 'Abrir términos del servicio',
      'Delete Activity': 'Eliminar actividad',
      'All': 'Todo',
      'Write a comment...': 'Escribe un comentario...',
      'Upgrade': 'Mejorar plan',
      'Training Label': 'Etiqueta de entrenamiento',
      'Search ingredient database...': 'Buscar en la base de ingredientes...',
      'Search chicken, oats, sweet, pasta...':
          'Buscar pollo, avena, dulce, pasta...',
      'Schedule': 'Horario',
      'Saved': 'Guardado',
      'Save 1 serving': 'Guardar 1 ración',
      'Required': 'Obligatorio',
      'Primary metric': 'Métrica principal',
      'Post-Workout Story': 'Historia post-entrenamiento',
      'Notes': 'Notas',
      'Ingredients': 'Ingredientes',
      'HRV': 'HRV',
      'Failed to send message': 'No se pudo enviar el mensaje',
      'Equipment': 'Equipamiento',
      'Edit Workout': 'Editar entrenamiento',
      'Critical Power (CP)': 'Potencia crítica (CP)',
      'Contact support': 'Contactar soporte',
      'Rotate left': 'Girar a la izquierda',
      'Rotate right': 'Girar a la derecha',
      'Tilt up': 'Inclinar hacia arriba',
      'Tilt down': 'Inclinar hacia abajo',
      'Pause animation': 'Pausar animación',
      'Resume animation': 'Reanudar animación',
      'Reset view': 'Restablecer vista',
      'Strava is not connected. Connect your account in settings.':
          'Strava no está conectado. Conecta tu cuenta en los ajustes.',
      'Strava synced: {count} new workouts.':
          'Strava sincronizado: {count} nuevos entrenamientos.',
      'time': 'tiempo',
      'All sports': 'Todos los deportes',
      'Walking': 'Caminata',
      'Swimming': 'Natación',
      'Hiking trails': 'Rutas de senderismo',
      'Claimed territories': 'Territorios reclamados',
      'Rival territories': 'Territorios rivales',
      'Dark map mode': 'Modo oscuro del mapa',
      'Search place or area': 'Buscar lugar o zona',
      'Search place or area...': 'Buscar lugar o zona...',
      'Territory': 'Territorio',
      'Territory conquest': 'Conquista de territorio',
      '{label} • {area} • #{rank}': '{label} • {area} • #{rank}',
      '{label} • #{rank}': '{label} • #{rank}',
      'Light map': 'Mapa claro',
      'Dark map': 'Mapa oscuro',
      'Loading routes...': 'Cargando rutas...',
      '{count} routes • {dist}': '{count} rutas • {dist}',
      'Show all': 'Mostrar todo',
      'Route Planner': 'Planificador de rutas',
      'Rest day or no workout': 'Día de descanso o sin entrenamiento',
      'Coach can schedule {count} sessions here':
          'El entrenador puede programar {count} sesiones aquí',
      'Coach uses priority to pick the main taper and race-week focus.':
          'El entrenador usa la prioridad para elegir el taper principal y el enfoque de la semana de carrera.',
      'Muscles & Strength': 'Músculos y fuerza',
      'Close search': 'Cerrar búsqueda',
      'Search log': 'Buscar en registro',
      'Search run or note': 'Buscar carrera o nota',
      'Search run or note...': 'Buscar carrera o nota...',
      'Average': 'Promedio',
      'Set monthly volume goal': 'Establecer objetivo mensual de volumen',
      'Set weekly volume goal': 'Establecer objetivo semanal de volumen',
      'Goal reached!': '¡Objetivo cumplido!',
      'Ahead +{dist}': 'Adelantado +{dist}',
      'Behind {dist}': 'Atraso {dist}',
      'On goal pace': 'A ritmo del objetivo',
      '{dist} remaining': 'Faltan {dist}',
      '{goal} {dist}, tap to edit': '{goal} {dist}, toca para editar',
      'Monthly goal': 'Objetivo mensual',
      '{pct}% complete': '{pct} % completado',
      'Adjust monthly goal in mi': 'Ajustar objetivo mensual en mi',
      'Adjust monthly goal in km': 'Ajustar objetivo mensual en km',
      'Adjust weekly goal in mi': 'Ajustar objetivo semanal en mi',
      'Adjust weekly goal in km': 'Ajustar objetivo semanal en km',
      'No activities yet': 'Aún no hay actividades',
      'Tap the + button above to log your first run or sync your Strava account.':
          'Toca el botón + arriba para registrar tu primera carrera o sincronizar tu cuenta de Strava.',
      'No activities match the filter':
          'Ninguna actividad coincide con el filtro',
      'DISTANCE & TIME': 'DISTANCIA Y TIEMPO',
      '+{m} m elevation gain': '+{m} m desnivel positivo',
      'Flat terrain': 'Terreno llano',
      'HEART RATE & LOAD': 'FC Y CARGA',
      'PERCEIVED EFFORT': 'ESFUERZO PERCIBIDO',
      'Effort {rpe}/10': 'Esfuerzo {rpe}/10',
      'No HR sensor': 'Sin sensor FC',
      'GEAR & TYPE': 'EQUIPO Y TIPO',
      'Race': 'Carrera',
      'All-out race': 'Carrera a tope',
      'Regular workout': 'Entrenamiento normal',
      '🏁 {label}': '🏁 {label}',
      'Aerobic': 'Aeróbico',
      'Tempo': 'Tempo',
      'Base': 'Base',
      'Monthly volume goal': 'Objetivo mensual de volumen',
      'Weekly volume goal': 'Objetivo semanal de volumen',
      'Track ongoing mileage progress against the month pace.':
          'Sigue el progreso del kilometraje frente al ritmo del mes.',
      'Goal appears in the weekly overview and WidgetKit card.':
          'El objetivo aparece en el resumen semanal y en la tarjeta WidgetKit.',
      'Target distance ({unit})': 'Distancia objetivo ({unit})',
      'Delete goal?': '¿Eliminar objetivo?',
      'Are you sure you want to remove the saved volume goal?':
          '¿Seguro que quieres eliminar el objetivo de volumen guardado?',
      'Delete goal': 'Eliminar objetivo',
      'Save goal': 'Guardar objetivo',
      'REST': 'DESCANSO',
      'Balanced': 'Equilibrado',
      'Record options': 'Opciones del registro',
      'Sort equipment': 'Ordenar equipamiento',
      'Equipment item actions': 'Acciones del equipamiento',
      'Connection options': 'Opciones de conexión',
      'Use arrow keys to pan, plus or minus to zoom':
          'Usa las flechas para mover, más o menos para hacer zoom',
      'Interactive map': 'Mapa interactivo',
      'Route planner map': 'Mapa del planificador de rutas',
      'Route preview map': 'Mapa de vista previa de ruta',
      'Live spectator tracking map':
          'Mapa de seguimiento en vivo para espectadores',
      'Masked route preview map': 'Mapa de vista previa de ruta oculta',
      'Workout route map': 'Mapa de la ruta del entrenamiento',
      'Privacy zone map': 'Mapa de zona de privacidad',
      'Ghost duel comparison map': 'Mapa comparativo del duelo fantasma',
      'Map layers': 'Capas del mapa',
      'Align north': 'Orientar al norte',
      'Discard recovery checkpoint?': '¿Descartar punto de recuperación?',
      'This permanently deletes the interrupted workout checkpoint and cannot be undone.':
          'Esto elimina permanentemente el punto guardado del entrenamiento interrumpido.',
      'Confirm training purchase?': '¿Confirmar compra de entrenamiento?',
      'Start "{name}" for {cost} coins?':
          '¿Iniciar "{name}" por {cost} monedas?',
      'Sign sponsor contract?': '¿Firmar contrato de patrocinio?',
      'Upgrade structure?': '¿Mejorar estructura?',
      'Upgrade {name} to Level {level} for {cost} stamina points?':
          '¿Mejorar {name} al nivel {level} por {cost} puntos de resistencia?',
      'Delete set?': '¿Eliminar serie?',
      'Remove set #{number} from {exercise}?':
          '¿Eliminar la serie #{number} de {exercise}?',
      'Refund talent rank?': '¿Reembolsar rango de talento?',
      'Refund {points} from "{name}" for {coins}?':
          '¿Reembolsar {points} de "{name}" por {coins}?',
      'Refund': 'Reembolsar',
      'Load talent preset?': '¿Cargar preajuste de talentos?',
      'Load "{name}" for {cost} coins? Current build ranks will be replaced.':
          '¿Cargar "{name}" por {cost} monedas? Los rangos actuales se reemplazarán.',
      'Load "{name}" and replace your current build ranks?':
          '¿Cargar "{name}" y reemplazar tus rangos actuales?',
      'Remove route stop?': '¿Eliminar parada de la ruta?',
      'Remove "{name}" from this itinerary?':
          '¿Eliminar "{name}" de este itinerario?',
      'Delete stop': 'Eliminar parada',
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
    'Spravovat': 'Manage',
    'Aktivovat': 'Activate',
    'Obnovit': 'Restore',
    'Osobní rekordy': 'Personal Bests',
    'Připravenost': 'Readiness',
    'Optimální': 'Optimal',
    'Regenerace': 'Recovery',
    'Klidový tep': 'Resting HR',
    'JAZYK A REGION': 'LANGUAGE & REGION',
    'PŘEDPLATNÉ & VIP ČLENSTVÍ': 'SUBSCRIPTION & VIP MEMBERSHIP',
    'REŽIM APLIKACE A SÍTĚ': 'APPLICATION & NETWORK MODE',
    'GRAFIKA A HAPTIKA (VÝKON MOBILU)': 'GRAPHICS & HAPTICS (PERFORMANCE)',
    'AI TRENÉR (COACH ENGINE)': 'AI COACH (COACH ENGINE)',
    'PŘIPOJENÉ SPORTOVNÍ SLUŽBY': 'CONNECTED FITNESS SERVICES',
    'PRŮVODCE A REGULACE': 'GUIDE & COMPLIANCE',
    'O APLIKACI': 'ABOUT',
    'Běh': 'Run',
    'Kolo': 'Bike',
    'Sdílet': 'Share',
    'Uložit PNG': 'Save PNG',
    'Vše': 'Everything',
  };
}
