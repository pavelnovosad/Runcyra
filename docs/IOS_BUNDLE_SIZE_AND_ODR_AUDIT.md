# iOS Bundle Size & On-Demand Resources Audit (`Runner.app`)

Naměřený rozpad zkompilovaného Release buildu `build/ios/iphoneos/Runner.app` (celkem **620.3 MB**):

| Položka | Velikost | Podíl | Poznámka |
|---|---:|---:|---|
| `Frameworks/UnityFramework.framework` | 329 MB | 53.0 % | Unity engine + C# / IL2CPP binárka |
| `Data/` (Unity scény & assety) | 163 MB | 26.3 % | Stadion, kampus, textury pro Unity |
| `Frameworks/App.framework` | 62 MB | 10.0 % | Dart AOT (~29 MB) + `flutter_assets/` (33 MB) |
| `Frameworks/Flutter.framework` | 9.5 MB | 1.5 % | Flutter engine |
| `Frameworks/RevenueCat.framework` | 9.4 MB | 1.5 % | Monetizace / předplatné |
| `Watch/` (`RunCyraWatch.app`) | 1.7 MB | 0.3 % | watchOS aplikace + komplikace |
| `Assets.car` + `Runner` + `PlugIns` + ostatní | ~45.7 MB | 7.4 % | Ostatní CocoaPods & Widgety |

### Rozpad `flutter_assets/` (33 MB)
- `assets/backgrounds`: **12 MB** (0 referencí v `lib/` a `test/` — **odstraněno z `pubspec.yaml`**, okamžitá úspora 12 MB bez mazání zdrojových souborů na disku).
- `assets/anatomy`: **8.4 MB** (používané anatomické desky 3D/2D svalového atlasu).
- `assets/models`: **6.7 MB** (`.glb` modely).
- `assets/recipes`: **4.4 MB** (obrázky receptů).

---

## Jak dostat finální App Store IPA ze ~620 MB pod ~150–180 MB

79.3 % velikosti aplikace (`492 MB`) tvoří **Unity 3D (`UnityFramework.framework` + `Data/`)**.

1. **Oddělení Unity `Data/` přes iOS On-Demand Resources (ODR) nebo AssetBundles (úspora ~150 MB)**
   - V Unity (`Build Settings -> iOS`) zapnout **Addressables / On-Demand Resources** pro `Campus` a `Stadium` scény.
   - Základní stažení z App Storu pak obsahuje jen lehký shell a 3D stadion se stáhne na vyžádání až po otevření `Game`.
2. **Stripping symbolů & IL2CPP optimalizace v Unity (úspora ~180–220 MB)**
   - V `Unity-iPhone` / `UnityFramework` build settings nastavit:
     - `STRIP_INSTALLED_PRODUCT = YES`
     - `DEAD_CODE_STRIPPING = YES`
     - `DEBUG_INFORMATION_FORMAT = dwarf-with-dsym` (dSYM se nahraje zvlášť do App Store Connect, ne do uživatelské binárky)
     - V Unity Player Settings nastavit `Managed Stripping Level = High` a `Compression Method = LZ4HC`.
3. **Konverze zbylých PNG v `assets/anatomy` a `assets/recipes` na WebP**
   - Flutter nativně podporuje `.webp` na iOS; převod dokáže snížit `flutter_assets` o dalších ~5–7 MB bez viditelné ztráty kvality.
