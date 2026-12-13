# RunCyra – Master UX Průchod, Lokalizace & Ergonomie
## Detailní audit nového uživatele a konkrétní předpis změn

> **Projekt:** RunCyra Athletics & Olympic Performance Ecosystem  
> **Cílový standard:** Cyber-Athletics Luxury v3.0.0  
> **Oblast šetření:** Onboarding, Prázdné stavy, Chybové stavy, Offline chování, Lokalizace CS/EN, Přístupnost & Dotykové plochy  
> **Stav implementace:** Specifikace a audit pro implementační tým (bez přímého zásahu do `lib/` a `unity/`)  
> **Datum:** 2026-10-05

---

## 1. Exekutivní souhrn auditu nového uživatele

Komplexní průchod aplikací z pohledu nového uživatele (první spuštění, bez předešlých dat, v offline i online režimu, v české i anglické lokalizaci) odhalil kritická místa v uživatelském zážitku:

| Doména auditu | Počet nálezů | Závažnost | Klíčový dopad na nového uživatele |
|---|:---:|:---:|---|
| **1. Onboarding & First-Run** | **14** | **Vysoká** | Jazykový mišmaš (hardcoded CZ v EN verzi), závislost na externí síti (Wikimedia SVG), absence vysvětlení offline výhod. |
| **2. Prázdné stavy (Empty States)** | **28** | **Vysoká** | Pouze 9 z 357 obrazovek používá `CyraEmptyState`. Nový uživatel vidí prázdné plochy nebo vynulované grafy bez naváděcího CTA. |
| **3. Chybové stavy & Oprávnění** | **19** | **Kritická** | Tiché pády (`catch (_) {}`), černá obrazovka při odmítnutí kamery u barcode skeneru, 108 nejednotných `SnackBar` hlášek. |
| **4. Offline-First chování** | **8** | **Střední** | Hardcoded české hlášky v `OfflineModeService`, matoucí názvosloví ("Desktop Dev" vs "Offline"), síťové timeouty. |
| **5. Lokalizace (CS vs EN)** | **546** | **Vysoká** | 514 chybějících klíčů v `_translations['cs']`, 32 string interpolation chyb v `.tr()`, hybridní klíče typu `Frekvence (Frequency)`. |
| **6. Ergonomie & Přístupnost** | **67** | **Střední** | 58 dotykových prvků menších než 44×44 dp, texty s nízkým kontrastem (< 4.5:1) na obsidianovém pozadí. |

---

## 2. Písařský audit onboardingu (First-Run Experience)

### 2.1 Analýza `welcome_onboarding_screen.dart`
Obrazovka prvního spuštění trpí čtyřmi zásadními UX defekty:

1. **Jazyková nekonzistence v Google Sign-In sekci (řádky 690–745):**
   - V anglické lokalizaci aplikace se uživateli zobrazují natvrdo zapsané české texty:
     - `'Přihlášen jako'` (ř. 691)
     - `'Google Uživatel'` (ř. 700)
     - `'Odhlásit'` (ř. 722)
     - `'Již máte účet RUNCYRA?'` (ř. 728)
     - `'Přihlaste se přes Google pro obnovení vašich dat nebo pro registraci nového profilu.'` (ř. 737)
   - **Předpis změny:** Nahradit anglickými klíči s voláním `.tr()`:
     ```dart
     'Signed in as'.tr()
     'Google Athlete'.tr()
     'Sign out'.tr()
     'Already have a RUNCYRA account?'.tr()
     'Sign in with Google to restore your cloud backup or register a new athlete profile.'.tr()
     ```
2. **Kritická závislost na externí síti v offline režimu (řádek 757):**
   - Tlačítko Google přihlášení stahuje ikonu z externí URL:
     `Image.network('https://upload.wikimedia.org/wikipedia/commons/c/c1/Google_%22G%22_logo.svg')`
   - **Důsledek:** Při prvním spuštění v letadle / bez signálu obrázek selže, aktivuje error builder a vyvolá dojem rozbité aplikace.
   - **Předpis změny:** Nahradit lokálním vektorovým assetem nebo vestavěnou ikonou `Icons.g_mobiledata_rounded` / `assets/branding/google_g.svg`.
3. **Neznámé volby bez překladu (řádky 210–330):**
   - Popisky a volby dotazníku postrádají `.tr()`:
     - `'Athlete name'`, `'Your athlete name'`, `'Primary goal'`
     - Volby: `'Build consistency'`, `'Chase performance'`, `'Return after a break'`, `'Prepare for racing'`
     - Týdenní rytmus: `'2 days / week'`, `'4 days / week'`, `'6 days / week'`, `'Flexible'`
     - Návratový tlak: `'Private focus'`, `'Rival pressure'`, `'Team battle'`, `'Shareable wins'`
   - **Předpis změny:** Zabalit všechny řetězce voleb do `.tr()` a doplnit odpovídající záznamy do `_translations['cs']`.
4. **Vizuální přehlcení před zadáním jména:**
   - Nový uživatel vidí nejprve rozsáhlou kartu adaptivního dashboardu se 4 podsekcemi, aniž by chápal proč.
   - **Doporučení UX:** Rozdělit onboarding na 3 přehledné kroky s indikátorem postupu (Stepper):
     - Krok 1: Identita atleta (Jméno, disciplína, cíl).
     - Krok 2: Týdenní tréninkový rytmus a biometrický základ.
     - Krok 3: Volba režimu (Offline Standalone vs Google Cloud Backup) s okamžitým náhledem dashboardu.

### 2.2 Analýza `character_creation_screen.dart`
1. **Chybějící lokalizace záhlaví kroků (řádky 136–142):**
   - Pole `final titles = ['Your Name', 'Athlete Type', 'Focus Event', 'Appearance'];` nepoužívá `.tr()`.
   - Podtitulky kroků 1 a 3 jsou anglicky bez překladu.
   - **Předpis změny:** `titles[_step].tr()` a lokalizace všech podtitulů.
2. **Nepovolené lokální barevné konstanty (řádky 31–36):**
   - Používá vlastní `Color(0xFF0D1117)` a `Color(0xFF00D1FA)` místo tokenů `AppTheme.obsidian950` a `AppTheme.cyanAccent`.
   - **Předpis změny:** Nahradit importem `package:runcyra/widgets/cyra/cyra.dart` a tokeny z `tokens.json`.

---

## 3. Předpis pro prázdné stavy (Empty States Master Specification)

### 3.1 Problém stávajícího stavu
Nový uživatel má po registraci prázdnou databázi:
- Žádné absolvované běhy (`TrainingLogScreen`).
- Žádná zapsaná jídla dne (`NutritionScreen`).
- Žádné příspěvky v klubu (`FeedScreen`).
- Žádné osobní rekordy na stadionu (`AthleticsLeaderboardScreen`).
- Žádné uložené lékařské zprávy (`HealthRecordsVaultScreen`).

Většina těchto obrazovek buď:
- Zobrazí holou plochu (např. `NutritionScreen` ř. 1802 má pouze `if (entries.isNotEmpty)` a při prázdnu nevykreslí nic kromě drobného tlačítka `+`).
- Zobrazí vynulovaný prstenec (0 kcal / 0 km) působící nevlídně a chladně.
- Zobrazí holý nápis bez akčního tlačítka.

### 3.2 Standard `CyraEmptyState` pro všechny moduly
Každá obrazovka se seznamem musí při prázdném stavu implementovat komponentu `CyraEmptyState` s těmito 4 povinnými atributy:
1. **Tematická ikona** s radiálním světelným halem v barvě disciplíny.
2. **Jasný a vstřícný titulek** vysvětlující stav.
3. **Motivační kontextová zpráva** ("Proč by měl uživatel akci provést?").
4. **Přímé akční tlačítko (CTA)** které okamžitě otevře příslušný formulář.

### 3.3 Katalog prázdných stavů pro hlavní moduly

#### 🏃 A. Tréninkový deník (`training_log_screen.dart`)
```dart
CyraEmptyState(
  icon: Icons.directions_run_rounded,
  title: 'Zatím žádné tréninky'.tr(),
  message: 'Zaznamenej svůj první výběh nebo intervaly. RunCyra z nich spočítá tvé tréninkové zóny a připravenost na další den.'.tr(),
  accent: AppTheme.cyanAccent,
  actionLabel: 'Zaznamenat aktivitu'.tr(),
  onAction: () => _openActivityRecording(),
)
```

#### 🥗 B. Výživa a metabolické jídlo (`nutrition_screen.dart`)
```dart
CyraEmptyState(
  icon: Icons.restaurant_rounded,
  title: 'Dnes zatím nic nezaznamenáno'.tr(),
  message: 'Zapiš své snídaňové nebo předtréninkové jídlo. Získáš okamžitý přehled o stavu glykogenu a načasování bílkovin.'.tr(),
  accent: AppTheme.emeraldAccent,
  actionLabel: 'Přidat první jídlo'.tr(),
  onAction: () => _navigateToCategorySelector(),
)
```

#### 👥 C. Klubový a štafetový feed (`feed_screen.dart`)
```dart
CyraEmptyState(
  icon: Icons.diversity_3_rounded,
  title: 'V klubu je zatím klid'.tr(),
  message: 'Staň se prvním, kdo dnes vyrazí na dráhu. Dokonči trénink a sdílej své mezičasy a tempo se syndikátem.'.tr(),
  accent: AppTheme.crimsonAccent,
  actionLabel: 'Vyrazit na stadion'.tr(),
  onAction: () => _openEventHub(),
)
```

#### 🏆 D. Osobní rekordy a stadion (`athletics_leaderboard_screen.dart`)
```dart
CyraEmptyState(
  icon: Icons.emoji_events_rounded,
  title: 'Žádné ratifikované časy'.tr(),
  message: 'Vstup do 3D stadionu, zvol sprint na 100m nebo skok o tyči a stanov svůj první oficiální základní výkon.'.tr(),
  accent: AppTheme.goldAccent,
  actionLabel: 'Vstoupit do 3D arény'.tr(),
  onAction: () => _enterStadium(),
)
```

#### 🔒 E. Biometrický trezor (`health_records_vault_screen.dart`)
```dart
CyraEmptyState(
  icon: Icons.health_and_safety_rounded,
  title: 'Trezor je prázdný'.tr(),
  message: 'Tvá zdravotní data jsou uložena výhradně v šifrované paměti telefonu (AES-256). Přidej výsledky krevních testů nebo laktátu.'.tr(),
  accent: AppTheme.success,
  actionLabel: 'Přidat laboratorní záznam'.tr(),
  onAction: () => _addHealthRecord(),
)
```

---

## 4. Předpis pro chybové stavy & Odolnost vůči pádům (Error Handling)

### 4.1 Zákaz tichých pádů (No Silent Swallowed Exceptions)
- **Nález:** V `activity_recording_screen.dart` (ř. 150) a `UserProfileService` se vyskytují bloky `catch (_) { return null; }` a následné tiché ukončení funkce bez notifikace.
- **Předpis změny:** Každá zachycená výjimka ovlivňující uživatelskou akci musí:
  1. Zalogovat přesnou technickou chybu pro diagnostiku (`debugPrint`).
  2. Zobrazit uživatelsky srozumitelné dialogové okno (`CyraModal`) nebo banner s návrhem řešení (např. *"Nepodařilo se uložit trénink do lokální paměti. Zkontrolujte prosím volné místo v úložišti."*).

### 4.2 Robustní ošetření oprávnění (Hardware Permissions Graceful Recovery)
1. **Kamera & Čtečka čárových kódů (`barcode_scanner_screen.dart`):**
   - **Stávající stav:** `MobileScannerController` se vytváří přímo v `build()` metodě a nemá specifikován `errorBuilder`.
   - **Předpis změny:**
     - Přesunout inicializaci kontroléru do `initState()`.
     - Implementovat `errorBuilder` pro `MobileScanner`:
       ```dart
       errorBuilder: (context, error, child) {
         return Center(
           child: CyraEmptyState(
             icon: Icons.no_photography_rounded,
             title: 'Přístup ke kameře byl odepřen'.tr(),
             message: 'Pro skenování čárových kódů sportovních potravin povolte aplikaci přístup k fotoaparátu v nastavení telefonu.'.tr(),
             accent: AppTheme.danger,
             actionLabel: 'Otevřít nastavení systému'.tr(),
             onAction: () => openAppSettings(),
           ),
         );
       }
       ```
2. **GPS Poloha (`activity_recording_screen.dart`):**
   - **Předpis změny:** Před zahájením záznamu ověřit stav polohových služeb. Pokud je poloha vypnuta nebo zamítnuta, nabídnout přímou volbu:
     - [Tlačítko 1]: Povolit GPS v nastavení.
     - [Tlačítko 2]: Přepnout na indoor režim (běžecký trenažér / manuální stopky).
3. **Bluetooth BLE Snímače (`sensor_unlock_hub_screen.dart`):**
   - Pokud je Bluetooth vypnuté na úrovni operačního systému, nezahajovat nekonečné skenování, ale zobrazit stav: *"Bluetooth je vypnuté. Zapněte Bluetooth pro spojení s hrudním pásem."*

### 4.3 Sjednocení SnackBar hlášek na Cyber-Athletics styl
- **Nález:** 108 obrazovek volá nativní `ScaffoldMessenger.of(context).showSnackBar(SnackBar(...))`.
- **Předpis změny:** Vytvořit jednotnou pomocnou metodu `CyraFeedback.show(context, message, {variant})`:
  - Pozadí: Translucentní obsidian (`rgba(7, 11, 25, 0.94)`) s 1px specular rim borderem.
  - Plovoucí pilulka zarovnaná nad spodním navigačním dokem (`behavior: SnackBarBehavior.floating`, radius: 16px).
  - Taktilní haptická odezva při zobrazení (`HapticFeedback.lightImpact()`).

---

## 5. Předpis pro offline chování (Offline-First Architecture)

### 5.1 Názvosloví a lokalizace v `OfflineModeService`
1. **Stávající stav:**
   V `lib/services/offline/offline_mode_service.dart` jsou texty stavů zapsány výhradně v češtině (ř. 78–84):
   `statusTitle => _isOfflineMode ? 'Režim Offline (Plně na zařízení)' : 'Režim Online (Vývojový server)';`
2. **Předpis změny:**
   Zavést plnou lokalizaci přes klíče:
   - EN: `'Offline Standalone (100% On-Device)'` vs `'Online Connected (Cloud Sync)'`
   - CS: `'Offline Standalone (100% na zařízení)'` vs `'Online propojeno (Synchronizace)'`
3. **Odstranění vývojářského žargonu pro koncové uživatele:**
   V produkčním buildu nahradit termín `"Online (Vývojový server localhost:3000)"` termínem `"Cloudová synchronizace"`. Běžného uživatele pojem "vývojový server" mate.

### 5.2 Pravidla pro offline integritu
1. **Nulové blokující síťové volání:**
   Při spuštění aplikace nesmí být žádný síťový požadavek blokující (`await`) pro vykreslení prvního snímku. Všechna data se čtou z lokální mezipaměti.
2. **Offline mapové podklady:**
   Tréninková mapa v `map_screen.dart` musí mít vestavěnou minimální offline vektorovou mřížku pro případ, že uživatel běží v hlubokém lese bez mobilních dat.
3. **Generování syntetického počasí:**
   Pokud je aplikace offline, počasí na stadionu v `weather_service.dart` se generuje z lokálního klimatického modelu daného ročního období, aby nebyla zobrazena prázdná karta teploty.

---

## 6. Audit úplnosti lokalizace & Zadání majitele: English-First

> **ZÁVAZNÉ ZADÁNÍ OD MAJITELE APLIKACE (Product Owner Directive):**  
> 1. Celá aplikace je **primárně a výchozím způsobem v ANGLIČTINĚ** (`Locale('en')`).  
> 2. Všechny zdrojové řetězce v kódu (`lib/`) musí být výhradně v čisté angličtině.  
> 3. Čeština (`cs`) a další jazyky (`de`, `es`) jsou **volitelně přepínatelné**.  
> 4. **Přepínač jazyka v Nastavení je povinná, vysoce viditelná součást UX**, nikoliv skrytý formulářový prvek.

---

### 6.1 Povinný přepínač jazyka v Nastavení (Mandatory Settings Language Switcher)

#### Stávající stav (Anti-pattern v `settings_screen.dart` ř. 1507–1520):
Přepínač jazyka je pohřben na řádku 1507 v hloubi Nastavení uvnitř staré šedé karty jako standardní nevzhledný Material `DropdownButtonFormField` s textem `color: Colors.grey.shade600`.

#### Nový předpis specifikace pro implementaci:
Přepínač jazyka musí být přesunut na samotný vrchol sekce **General / System Settings** jako prémiová komponenta standardu Cyber-Athletics Luxury:
1. **Umístění:** Hned pod kartu identity atleta v `settings_screen.dart`.
2. **Forma:** Elegantní skleněný `CyraSegmentedControl` nebo horizontální řada skleněných pilulek (`CyraCard` / `CyraBadge`):
   - `🇺🇸 English` (Výchozí / Active)
   - `🇨🇿 Čeština`
   - `🇩🇪 Deutsch`
   - `🇪🇸 Español`
3. **Interakce & Haptika:**
   - Klepnutí na jazykovou volbu okamžitě vyvolá `HapticFeedback.selectionClick()`.
   - Změna stavu v `AppLocaleController.instance.setLocaleCode(code)` okamžitě reaktivně překreslí celý strom widgetů bez nutnosti restartu aplikace.
   - Plovoucí potvrzovací toast (`CyraFeedback`): např. *"Language updated to English"* nebo *"Jazyk byl přepnut na češtinu"*.

---

### 6.2 Pravidlo English-First pro všechny zdrojové řetězce v kódu

Všechny klíče v kódu Flutter i Unity musí být výhradně v čisté angličtině:
- ❌ **ZAKÁZÁNO:** Používat jako klíč česká slova: `'Běh'.tr()`, `'Kolo'.tr()`, `'Kalibrace zón'.tr()`.
- ✅ **POVINNÉ:** Klíčem je vždy čistý anglický text: `'Running'.tr()`, `'Cycling'.tr()`, `'Zone Calibration'.tr()`.
- **Překlad do češtiny:** Všechny české ekvivalenty jsou uloženy výhradně v souboru `app_strings.dart` v mapě `_translations['cs']`.

---

### 6.3 Výsledky kvantitativního auditu klíčů
- **Celkem klíčů v české tabulce `app_strings.dart`:** **1 794 klíčů**
- **Celkem volání `.tr()` v kódu aplikace:** **2 030 klíčů**
- **Nalezeno chybějících klíčů v `_translations['cs']`:** **514 klíčů** (tyto řetězce spadnou do nouzového regexu nebo zůstanou v angličtině)

---

### 6.4 Závažná zjištění a anti-patterny v překladech

#### A. Řetězce s interpolací volající `.tr()` (32 kritických chyb)
Vývojáři volali `.tr()` na již dynamicky interpolované řetězce, což spolehlivě rozbije vyhledání v překladové tabulce:
```dart
// ❌ CHYBNÝ KÓD V APLIKACI:
'${entries.length} ATHLETES TRACKED'.tr()
'${snapshot.tickets.length} ACTIVE FANTASY PICKS'.tr()
'Marked ${supplement.name} as taken.'.tr()
'Removed $athleteName from athlete watchlist'.tr()

// ✅ POŽADOVANÁ OPRAVA (pomocí .trWith nebo .trPlural):
'{count} ATHLETES TRACKED'.trWith({'count': entries.length})
'Marked {name} as taken.'.trWith({'name': supplement.name})
```

#### B. Hybridní "Česko-anglické" klíče přímo ve zdrojovém kódu
Některé obrazovky používají v kódu bizarní složeniny obou jazyků, které matou uživatele v obou lokalizacích:
- `'Frekvence (Frequency)'`
- `'Volume Tolerance (Tolerance objemu)'`
- `'Adherence & Willingness (Ochota cvičit & Logovat)'`
- `'Proud (Amplitude)'`
**Předpis změny:** Oddělit čistý anglický klíč a čistý český překlad:
- Klíč: `'Frequency'`, CS: `'Frekvence'`
- Klíč: `'Volume Tolerance'`, CS: `'Tolerance tréninkového objemu'`
- Klíč: `'Adherence & Willingness'`, CS: `'Ochota a disciplína'`

#### C. Chybějící překlady v registru obrazovek (`screen_registry.dart`)
Všech 54 položek v `screen_registry.dart` obsahuje natvrdo české názvy bez `.tr()`:
- `'Kalibrace zón (Lactate)'`
- `'Chronická zátěž & TSB'`
- `'Kardiovaskulární drift'`
- `'AI Superkompenzátor'`
**Předpis změny:** Nahradit anglickými klíči zabalenými do `.tr()`:
- `'Zone Calibration (Lactate)'.tr()`
- `'Chronic Load & TSB'.tr()`
- `'Cardiovascular Drift'.tr()`
- `'AI Supercompensation Taper'.tr()`
A do `app_strings.dart` doplnit české překlady do `_translations['cs']`.

---

## 7. Audit ergonomie, kontrastu a dotykových ploch

### 7.1 Velikosti dotykových ploch (Touch Target Matrix)
Dle standardů **Apple Human Interface Guidelines (min. 44×44 pt)** a **Google Android Accessibility Guidelines (min. 48×48 dp)** nesmí být žádný interaktivní prvek menší než tyto rozměry.

**Nález v aplikaci:** Detekováno **58 prvků** s dotykovou plochou pod 40 dp!
Příklady:
- `event_hub_screen.dart` (ř. 868): `IconButton` s výškou 8 dp.
- `home_screen.dart` (ř. 123): `IconButton` s šířkou 8 dp.
- `home_screen.dart` (ř. 2447): `InkWell` o šířce 30 dp.
- `gym_anatomy_atlas_screen.dart`: Plovoucí anatomické body o rozměrech 6×6 až 14×14 dp.

**Předpis změny pro dotykové plochy:**
1. Každý `IconButton` musí mít nastaveno minimální ohraničení:
   ```dart
   IconButton(
     constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
     padding: const EdgeInsets.all(10),
     ...
   )
   ```
2. Malé grafické badge a body na 3D modelu (svalové úpony) musí mít vnitřní neviditelný hit-box:
   ```dart
   // Vizuální tečka 12dp, ale interaktivní plocha 48x48dp:
   GestureDetector(
     behavior: HitTestBehavior.opaque,
     child: Container(
       width: 48,
       height: 48,
       alignment: Alignment.center,
       child: Container(width: 12, height: 12, decoration: ...),
     ),
   )
   ```

### 7.2 Kontrast textu na hlubokém obsidianovém plátně
Standard **Cyber-Athletics Luxury** striktně vyžaduje plnění kontrastního poměru **WCAG AA (min. 4.5:1 pro běžný text, 3:1 pro velký text)**:

| Token / Styl | Barva na `#030712` | Naměřený kontrast | WCAG Status | Předpis změn |
|---|---|:---:|:---:|---|
| Primary Text | `#F8FAFC` | 18.5 : 1 | **AAA (Excelentní)** | Ponechat jako výchozí pro nadpisy. |
| Secondary Text | `#94A3B8` | 9.8 : 1 | **AAA (Excelentní)** | Ponechat pro podtituly a labely. |
| Dim Metadata | `#64748B` | 5.2 : 1 | **AA (V pořádku)** | Ponechat pro méně důležitá metadata. |
| **White 42% alpha** | `rgba(255,255,255, 0.42)` | **4.1 : 1** | ❌ **FAIL (Pod 4.5:1)** | **Zvýšit na min. 55% alpha** (`#94A3B8`). |
| **White 35% alpha** | `rgba(255,255,255, 0.35)` | **3.4 : 1** | ❌ **FAIL (Kritické)** | **Zvýšit na min. 50% alpha**. |
| **Obsidian 600** | `#334155` | **1.88 : 1** | ❌ **FAIL (Nečitelné)** | **Zákaz pro text!** Používat pouze pro linky a neaktivní rámečky. |

### 7.3 Podpora zvětšení písma (Dynamic Type & Font Scaling)
- **Nález:** Mnoho karet používá fixní výšky kontejnerů (např. `height: 48` nebo `height: 120`).
- **Důsledek:** Pokud si uživatel se zhoršeným zrakem nastaví v iOS / Androidu zvětšení textu na 130%–150%, text přeteče kontejner a vyvolá žluto-černou chybu `RenderFlex overflowed by X pixels`.
- **Předpis změny:**
  - Všude nahradit fixní `height: X` vlastností `constraints: BoxConstraints(minHeight: X)`.
  - Pro horizontální řádky s textem použít `Expanded` nebo `Flexible` s `maxLines` a `TextOverflow.ellipsis`.

---

## 8. Prioritní implementační matice změn pro vývojový tým

```
Priorita   Oblast                  Konkrétní krok implementace
─────────────────────────────────────────────────────────────────────────────────────────────
P0 (Blok)  Architektura / Jazyk    Nastavit English-First (Locale('en')) jako výchozí pro celou aplikaci.
P0 (Blok)  Nastavení / UX          Implementovat prominentní skleněný přepínač jazyka (CyraSegmentedControl) na vrchol Settings.
P0 (Blok)  Onboarding              Odstranit Wikimedia síťovou URL z Google tlačítka.
P0 (Blok)  Onboarding              Převést české texty v _googleSignInSection do angličtiny ('Signed in as', 'Already have account').
P0 (Blok)  Chybové stavy           Doplnit errorBuilder pro MobileScanner v barcode_scanner.
P0 (Blok)  Prázdné stavy           Implementovat CyraEmptyState s CTA v Nutrition a Training Log.
P1 (Vysoká) Lokalizace             Opravit 32 interpolated volání .tr() na .trWith() / .trPlural().
P1 (Vysoká) Lokalizace             Doplnit 514 chybějících překladů do tabulky _translations['cs'].
P1 (Vysoká) Kód / Klíče            Vyčistit hybridní klíče v kódu a sjednotit všechny zdrojové klíče na čistou angličtinu.
P1 (Vysoká) Ergonomie              Zvětšit 58 dotykových ploch pod 44dp na min. 44×44 dp.
P1 (Vysoká) Kontrast               Zvýšit průhlednost textů z 35-42% na min. 55% (WCAG AA).
P2 (Střední) Sitemapy               Zabalit 54 položek v screen_registry.dart do anglických klíčů s .tr().
P2 (Střední) Offline               Odstranit 'Desktop Dev' žargon z produkčních textů a lokalizovat OfflineModeService.
─────────────────────────────────────────────────────────────────────────────────────────────
```
