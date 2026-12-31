import '../../models/athlete_trophy_case_models.dart';
import '../../widgets/effects/spatial_3d_trophy_showcase.dart';
import '../json_local_store.dart';

class AthleteTrophyCaseService {
  AthleteTrophyCaseService._();
  static final AthleteTrophyCaseService instance = AthleteTrophyCaseService._();

  static const String _trophiesStorageKey = 'athlete_trophies_catalog_v1';

  late final JsonLocalStore<List<AthleteTrophyItem>?> _trophiesStore =
      JsonLocalStore<List<AthleteTrophyItem>?>(
        key: _trophiesStorageKey,
        fromJson: (decoded) => decoded is List
            ? decoded
                  .map(
                    (e) =>
                        AthleteTrophyItem.fromJson(e as Map<String, dynamic>),
                  )
                  .toList()
            : null,
        toJson: (list) => list?.map((t) => t.toJson()).toList(),
        empty: () => null,
        cacheInMemory: false,
      );

  List<AthleteTrophyItem>? _trophiesCache;

  /// Clears cached trophy data on sign-out.
  void clearCache() {
    _trophiesCache = null;
    _trophiesStore.clearCache();
  }

  /// Default championship trophies and segment rewards
  List<AthleteTrophyItem> get defaultTrophies => [
    AthleteTrophyItem(
      id: 'trophy_prague_half',
      title: 'Generali Pražský Půlmaraton',
      subtitle: 'Zlatý Pohár Šampiona Divize',
      eventCategory: 'Silniční Půlmaraton',
      achievementValue: '1:24:18 (PB)',
      design: TrophyDesign.championshipCup,
      material: TrophyMaterial.gold24K,
      dateAchieved: DateTime.now().subtract(const Duration(days: 14)),
      isUnlocked: true,
      xpReward: 1200,
      loreDescription:
          'Zlatý pohár vykovaný pro elitního vytrvalce za pokoření hranice 1:25:00 na nábřežích Vltavy.',
    ),
    AthleteTrophyItem(
      id: 'trophy_letna_kom',
      title: 'Letenský KOM Štít',
      subtitle: 'Koruna Krále Stoupání k Metronomu',
      eventCategory: 'Strava Live Segment',
      achievementValue: '2:38 (KOM)',
      design: TrophyDesign.shieldAward,
      material: TrophyMaterial.cyberPlatinum,
      dateAchieved: DateTime.now().subtract(const Duration(days: 4)),
      isUnlocked: true,
      xpReward: 850,
      loreDescription:
          'Platinový heraldický štít udělovaný za absolutní ovládnutí 850m letenského stoupáku.',
    ),
    AthleteTrophyItem(
      id: 'trophy_strahov_sprint',
      title: 'Strahovská Rychlostní Hvězda',
      subtitle: 'Medaile za sub-50s Ovál 400m',
      eventCategory: 'Dráhová Atletika',
      achievementValue: '48.92s',
      design: TrophyDesign.starMedal,
      material: TrophyMaterial.gold24K,
      dateAchieved: DateTime.now().subtract(const Duration(days: 22)),
      isUnlocked: true,
      xpReward: 600,
      loreDescription:
          'Pozlacená osmicípá hvězda za explozivní laktátovou rychlost na olympijském tartanu.',
    ),
    AthleteTrophyItem(
      id: 'trophy_bechovice_prism',
      title: 'Běchovický Krystal Odolnosti',
      subtitle: 'Legendární 10K Silniční Klasika',
      eventCategory: 'Silniční 10K',
      achievementValue: '34:12',
      design: TrophyDesign.crystalPrism,
      material: TrophyMaterial.obsidianHolo,
      dateAchieved: DateTime.now().subtract(const Duration(days: 45)),
      isUnlocked: true,
      xpReward: 950,
      loreDescription:
          'Obsidiánový holografický hranol symbolizující nezlomnou vůli ve stoupání na Hrdlořezy.',
    ),
  ];

  /// Standard personal records
  AthletePersonalRecords get defaultPersonalRecords =>
      const AthletePersonalRecords(
        oneKm: Duration(minutes: 2, seconds: 52),
        fiveKm: Duration(minutes: 16, seconds: 45),
        tenKm: Duration(minutes: 34, seconds: 12),
        halfMarathon: Duration(hours: 1, minutes: 24, seconds: 18),
        marathon: Duration(hours: 3, minutes: 02, seconds: 40),
        vo2Max: 64,
        longestStreakDays: 42,
        totalKilometersAllTime: 2840.5,
      );

  /// Loads trophies merging local customizations
  Future<List<AthleteTrophyItem>> getTrophies() async {
    if (_trophiesCache != null) return _trophiesCache!;

    final loaded = await _trophiesStore.load();
    final list = loaded ?? List<AthleteTrophyItem>.from(defaultTrophies);
    _trophiesCache = list;
    return list;
  }

  /// Persists an unlocked or updated trophy in the user's showcase
  Future<void> unlockTrophy(AthleteTrophyItem trophy) async {
    final list = await getTrophies();
    final index = list.indexWhere((t) => t.id == trophy.id);
    if (index >= 0) {
      list[index] = trophy;
    } else {
      list.add(trophy);
    }
    _trophiesCache = list;
    await _trophiesStore.save(list);
  }

  /// Complete athlete identity summary
  Future<AthleteHolographicIdentity> getAthleteIdentity({
    String? athleteName,
  }) async {
    final trophies = await getTrophies();
    return AthleteHolographicIdentity(
      fullName: athleteName ?? 'Pavel Novosad',
      callsign: 'APEX PACER',
      divisionTier: 'PRO DIVISION I',
      licenseCode: 'CZE-ATH-2026-X9',
      athleteLevel: 48,
      totalTrophiesWon: trophies.where((t) => t.isUnlocked).length,
      records: defaultPersonalRecords,
      trophies: trophies,
    );
  }
}
