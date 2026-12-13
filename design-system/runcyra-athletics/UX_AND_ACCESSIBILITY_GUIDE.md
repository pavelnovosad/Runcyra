# RunCyra Athletics – UX, Ergonomics & Accessibility Specification

> **Standard:** Cyber-Athletics Luxury v3.0.0  
> **Source of Truth:** `MASTER.md` & `tokens.json`  
> **Target Audience:** Design system engineers & Flutter UI developers

---

## 1. Ergonomics & Touch Target Standards

V souladu se standardy **Apple Human Interface Guidelines (min. 44×44 pt)** a **Google Android Accessibility Guidelines (min. 48×48 dp)** platí v systému RunCyra následující striktní pravidla:

### 1.1 Pravidlo minimální dotykové plochy (Hit-Box Mandate)
Žádný interaktivní prvek (tlačítko, ikona, přepínač, tabulkový řádek, bod na 3D modelu) nesmí mít dotykovou plochu menší než **44×44 dp** (optimálně **48×48 dp**).

```dart
// ❌ ZAKÁZÁNO: Malá ikona bez paddingu a ohraničení:
IconButton(
  icon: const Icon(Icons.close, size: 18),
  onPressed: () => Navigator.pop(context),
)

// ✅ POVOLENO (Automaticky zajištěná minimální plocha 44x44):
IconButton(
  constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
  padding: const EdgeInsets.all(12),
  icon: const Icon(Icons.close, size: 20),
  onPressed: () => Navigator.pop(context),
)
```

### 1.2 Mikro-prvky s rozšířeným hit-boxem (Expanded Hit Area)
U drobných vizuálních prvků (např. 8dp indikační tečky, svalové body na anatomickém atlasu, zavírací křížky) musí být vizuální velikost oddělena od interaktivní velikosti pomocí `HitTestBehavior.opaque`:

```dart
GestureDetector(
  behavior: HitTestBehavior.opaque,
  onTap: () {
    HapticFeedback.selectionClick();
    onSelect();
  },
  child: Container(
    width: 48,
    height: 48,
    alignment: Alignment.center,
    child: Container(
      width: 10,
      height: 10,
      decoration: BoxDecoration(
        color: AppTheme.cyanAccent,
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: AppTheme.cyanAccent.withValues(alpha: 0.5),
            blurRadius: 8,
          ),
        ],
      ),
    ),
  ),
)
```

---

## 2. Kontrastní pravidla na obsidianovém plátně (WCAG AA/AAA)

Podklad aplikace je tvořen hlubokým vesmírným obsidianem (`#030712` a `#070B19`). Všechny texty musí striktně plnit **WCAG AA** (minimální kontrast 4.5:1 pro běžný text, 3:1 pro velký text):

| Typografická role | Token | Hex / Hodnota | Kontrast na `#030712` | WCAG Stupeň |
|---|---|---|:---:|:---:|
| **Primární nadpisy & čísla** | `--color-shell-text` | `#F8FAFC` | **18.5 : 1** | **AAA** |
| **Podtituly, popisky, labely** | `--color-shell-muted` | `#94A3B8` | **9.8 : 1** | **AAA** |
| **Metadata, inactive ikony** | `--color-shell-dim` | `#64748B` | **5.2 : 1** | **AA** |
| **Zvýraznění tréninku (Cyan)** | `--color-accent-training`| `#39E9FF` | **12.4 : 1** | **AAA** |
| **Zvýraznění regenerace (Magenta)** | `--color-accent-wellness`| `#FF31E3` | **6.8 : 1** | **AA** |
| **Zvýraznění výživy (Emerald)** | `--color-accent-nutrition`| `#34D399` | **10.1 : 1** | **AAA** |
| **Zvýraznění rekordů (Gold)** | `--color-accent-gold` | `#FBBF24` | **11.2 : 1** | **AAA** |

### ⚠️ Zákaz podbarveného textu s nízkou alfou:
- Nikdy nepoužívat `Colors.white.withValues(alpha: 0.40)` nebo nižší pro čitelný text (kontrast klesá pod 4.0:1 a text je pro uživatele nečitelný).
- Minimální povolená alfa bílého textu je **0.60** (`rgba(255, 255, 255, 0.60)`).
- Tmavě šedý odstín `#334155` (Obsidian 600) má kontrast pouze 1.88:1 – je přísně zakázán pro text a povolen pouze pro linky a neaktivní rámečky.

---

## 3. Standard prázdných stavů (`CyraEmptyState`)

Při nulovém počtu dat (nový uživatel, prázdný filtr, žádný záznam) je **přísně zakázáno** zobrazovat holou bílou/černou plochu nebo holý text `Center(child: Text('No data'))`.

### 3.1 Anatomie komponenty `CyraEmptyState`:
1. **Halo kontejner (96×96 dp):** Kruhový kontejner s radiálním gradientem a jemnou září v barvě akcentu daného modulu.
2. **Výstižná ikona (44 dp):** Piktogram reprezentující daný stav.
3. **Titulek (`titleMedium`):** Stručné sdělení v písmu *Outfit*.
4. **Vysvětlující zpráva (`bodyMedium`, barva `#94A3B8`):** Text vysvětlující uživateli hodnotu akce.
5. **Akční CTA tlačítko (`actionLabel` + `onAction`):** Přímý spouštěč akce s haptickou odezvou.

---

## 4. Standard chybových hlášení a zpětné vazby

### 4.1 Zákaz systémových dialogů a neostylovaných SnackBarů
Pro chybová hlášení a potvrzení se nepoužívá nativní šedý SnackBar. Používá se standardní skleněná plovoucí pilulka nebo `CyraModal`:

- **Translucentní báze:** `#070B19` s 1px skleněným odleskem `rgba(255, 255, 255, 0.12)`.
- **Barevný statusový indikátor:**
  - Chyba / zamítnutí: Neon Crimson (`#FF4D6A`).
  - Varování / upozornění: Olympic Gold (`#FBBF24`).
  - Úspěch: Emerald Mint (`#10B981`).
- **Haptika:** Okamžitý impuls `HapticFeedback.lightImpact()` při zobrazení hlášky.

---

## 5. Závazná pravidla lokalizace & English-First Mandát

> **Zadání majitele produktu:** Celá aplikace je **primárně a výchozím způsobem v ANGLIČTINĚ**. Čeština (a další jazyky) je volitelná a přepínatelná.

### 5.1 English-First jako jediný zdroj pravdy (Source of Truth)
1. **Zdrojové řetězce v kódu:**
   - Každý řetězec v kódu (UI texty, modely, chybové hlášky, notifikace, sitemapa) musí být napsán v čisté, idiomatické angličtině:
     ```dart
     Text('Olympic Stadium'.tr())
     Text('Lactate Threshold'.tr())
     Text('Build consistency'.tr())
     ```
   - ❌ **Přísný zákaz českých klíčů v kódu:** Žádné `'Běh'.tr()`, `'Kalibrace zón'.tr()`.
2. **České překlady v mapě `_translations['cs']`:**
   - Čeština se dodává jako překladová vrstva v souboru `lib/localization/app_strings.dart`.
3. **Zákaz string interpolation v `.tr()`:**
   - ❌ ZAKÁZÁNO: `'$count závodníků'.tr()` nebo `'${athlete.name} skončil'.tr()`
   - ✅ POVOLENO:
     ```dart
     '{count} athletes tracked'.trWith({'count': count})
     '{n} session|{n} sessions|{n} sessions'.trPlural(count)
     ```
4. **Žádné hybridní klíče:**
   - Klíč v kódu nesmí míchat oba jazyky dohromady (žádné `'Frekvence (Frequency)'`).
5. **Zákaz externích síťových assetů pro branding:**
   - Veškeré ikony (včetně log přihlašovacích služeb jako Google, Strava, Garmin) musí být uloženy lokálně ve vektorovém formátu SVG nebo načteny z lokálních fontů ikon pro zajištění 100% offline spolehlivosti.

---

## 6. Povinná UX komponenta: Prominentní přepínač jazyka (Language Switcher)

Vzhledem k mezinárodnímu zaměření a podpoře češtiny je **přepínač jazyka povinnou součástí hlavní obrazovky Nastavení** (`lib/screens/profile/settings_screen.dart`):

### 6.1 Vizuální podoba a specifikace:
- **Umístění:** Horní část sekce **General / Preferences** (hned pod kartou identity atleta).
- **Komponenta:** Skleněný segmentovaný přepínač `CyraSegmentedControl` nebo horizontální řada skleněných tlačítek `CyraCard`:
  ```
  [ 🇺🇸 English (Default) ]  [ 🇨🇿 Čeština ]  [ 🇩🇪 Deutsch ]  [ 🇪🇸 Español ]
  ```
- **Styl aktivního jazyka:**
  - Výplň: Translucentní Laser Cyan (`rgba(57, 233, 255, 0.16)`).
  - Ohraničení: 1px specular cyan rim border (`#39E9FF`).
  - Text: `AppTypography.bodyMedium` v tučném řezu (700) v barvě `#F8FAFC`.
- **Styl neaktivního jazyka:**
  - Výplň: Translucentní obsidian (`rgba(255, 255, 255, 0.03)`).
  - Text: `#94A3B8`.

### 6.2 Interakce a reaktivní změna stavu:
1. **Okamžitá odezva (Zero Lag):** Změna volby okamžitě aktivuje `AppLocaleController.instance.setLocaleCode(code)`.
2. **Taktilní haptika:** Každé klepnutí vyvolá `HapticFeedback.selectionClick()`.
3. **Okamžité překreslení:** Celý widget tree aplikace se okamžitě reaktivně překreslí do vybraného jazyka bez nutnosti restartovat aplikaci.
4. **Potvrzovací pilulka:** Zobrazí se diskrétní skleněný toast: *"Language switched to English"* / *"Jazyk byl přepnut na češtinu"*.

