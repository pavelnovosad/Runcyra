using System.IO;
using UnityEditor;
using UnityEngine;

public static class SetupGameDataCatalog
{
    private const string DataRoot = "Assets/GameData";
    private const string ResourcesRoot = "Assets/Resources";
    private const string CatalogPath = ResourcesRoot + "/RunCyraGameDataCatalog.asset";

    [MenuItem("RunCyra/Setup Game Data Catalog")]
    public static void Execute()
    {
        Directory.CreateDirectory(DataRoot);
        Directory.CreateDirectory(ResourcesRoot);

        var disciplines = new[]
        {
            Discipline("60m", "60m", "sprint", 60f, 44f, 7.05f, 13.0f, 1.04f, 15f, false, 0, 10f, "Explosive drive"),
            Discipline("100m", "100m", "sprint", 100f, 58f, 10.20f, 12.6f, 1.00f, 13f, false, 0, 10f, "Drive, lift, relax"),
            Discipline("200m", "200m", "sprint", 200f, 68f, 20.7f, 11.8f, 0.94f, 11f, false, 0, 20f, "Bend then float"),
            Discipline("400m", "400m", "sprint", 400f, 80f, 46.8f, 10.1f, 0.84f, 8f, false, 0, 100f, "Rhythm under fatigue"),
            Discipline("800m", "800m", "middle", 800f, 88f, 104f, 8.8f, 0.74f, 6f, false, 0, 100f, "Relaxed cadence"),
            Discipline("1500m", "1500m", "middle", 1500f, 94f, 232f, 8.2f, 0.68f, 5f, false, 0, 100f, "Economy and posture"),
            Discipline("110m Hurdles", "110H", "hurdles", 110f, 60f, 13.35f, 12.2f, 0.96f, 12f, true, 10, 10f, "Lead leg snapdown"),
            Discipline("400m Hurdles", "400H", "hurdles", 400f, 82f, 49.9f, 9.8f, 0.82f, 8f, true, 10, 100f, "Tall between hurdles"),
        };

        var equipment = new[]
        {
            Equipment("kit_pro_circuit", "Pro Circuit Kit", "kit", "rare", new Color(0.08f, 0.82f, 0.98f, 1f), -0.06f, 0.01f, 0.01f, 0.00f, 0.02f, 0.00f, false),
            Equipment("kit_world_elite", "World Elite Kit", "kit", "sponsor exclusive", new Color(0.98f, 0.72f, 0.18f, 1f), -0.12f, 0.02f, 0.02f, 0.02f, 0.02f, 0.00f, false),
            Equipment("spikes_carbon_start", "Carbon Start Spikes", "spikes", "elite", new Color(0.95f, 0.96f, 0.98f, 1f), -0.09f, 0.04f, 0.02f, 0.00f, 0.03f, 0.01f, false),
            Equipment("spikes_wet_grip", "Wet Grip Spikes", "spikes", "rare", new Color(0.20f, 0.60f, 0.96f, 1f), -0.04f, 0.01f, 0.00f, 0.01f, 0.02f, 0.05f, false),
            Equipment("recovery_boots", "Recovery Boots", "recovery", "rare", new Color(0.42f, 0.92f, 0.60f, 1f), 0f, 0f, 0f, 0.03f, 0f, 0f, false),
        };

        var sponsors = new[]
        {
            Sponsor("sponsor_local_deal", "Local Sponsor", 1, 0, 3, 6, 12, -0.035f, new Color(0.18f, 0.70f, 0.95f, 1f), "Finish top three locally"),
            Sponsor("sponsor_national_deal", "National Brand", 2, 500, 6, 12, 32, -0.065f, new Color(0.96f, 0.68f, 0.18f, 1f), "Set a legal season best"),
            Sponsor("sponsor_world_deal", "Global Sponsor", 3, 1500, 12, 26, 80, -0.10f, new Color(0.80f, 0.48f, 0.96f, 1f), "Win a championship final"),
        };

        var weather = new[]
        {
            Weather("clear", "Clear", new Color(0.64f, 0.79f, 0.86f), new Color(0.56f, 0.60f, 0.64f), 0.0045f, 0f, 0.42f, false, false, false),
            Weather("rain", "Rain", new Color(0.42f, 0.52f, 0.60f), new Color(0.38f, 0.43f, 0.48f), 0.0085f, 0.24f, 0.78f, true, false, false),
            Weather("cold", "Cold", new Color(0.72f, 0.82f, 0.88f), new Color(0.52f, 0.58f, 0.64f), 0.0062f, 0.14f, 0.45f, false, true, false),
            Weather("hot", "Hot", new Color(0.86f, 0.70f, 0.48f), new Color(0.68f, 0.58f, 0.45f), 0.0034f, 0.18f, 0.52f, false, false, true),
        };

        var achievements = new[]
        {
            Achievement("first_race", "First official race", "", 1, 10, "Complete any stadium event."),
            Achievement("first_win", "First win", "kit_elite_finish", 3, 50, "Win an official race."),
            Achievement("rhythm_master", "Rhythm master", "badge_rhythm_master", 2, 30, "Reach a 12-stride combo."),
        };

        var opponents = new[]
        {
            Opponent("fast_starter", "Fast Starter", 0.90f, 0.86f, 0.70f, 0.62f, 0.66f, new Color(0.90f, 0.24f, 0.20f), "Explodes from blocks, fades late."),
            Opponent("strong_finisher", "Strong Finisher", 0.66f, 0.70f, 0.78f, 0.90f, 0.82f, new Color(0.20f, 0.72f, 0.96f), "Dangerous in the final 30m."),
            Opponent("consistent_runner", "Consistent Runner", 0.76f, 0.76f, 0.76f, 0.76f, 0.78f, new Color(0.42f, 0.92f, 0.48f), "Clean race model, low variance."),
            Opponent("pressure_athlete", "Pressure Athlete", 0.72f, 0.78f, 0.82f, 0.78f, 0.92f, new Color(0.96f, 0.68f, 0.18f), "Gets better in finals."),
        };

        var meets = new[]
        {
            Meet("local_opener", "Local Opener", "local", "100m", false, false, true, 0, 0, 30, 18, 1),
            Meet("local_series", "Local Series", "local", "200m", false, false, true, 0, 0, 34, 20, 1),
            Meet("national_qualifier", "National Qualifier", "national", "100m", true, false, true, 4, 120, 45, 30, 2),
            Meet("national_championship", "National Championship", "national", "110m Hurdles", true, true, true, 8, 280, 60, 42, 3),
            Meet("continental_championship", "Continental Championship", "continental", "400m", true, true, true, 12, 600, 90, 70, 4),
            Meet("world_championship", "World Championship", "world", "100m", true, true, true, 18, 1400, 140, 110, 6),
        };

        var stadiumTiers = new[]
        {
            StadiumTier("local", "Local Track", 1, 0, 0, "dawn"),
            StadiumTier("national", "National Stadium", 2, 6, 250, "dusk"),
            StadiumTier("world", "World Championship Arena", 3, 14, 1200, "night"),
        };

        var careerPhases = new[]
        {
            CareerPhase("junior", "Junior", 0, 0, 45, 5),
            CareerPhase("pro", "Pro", 18, 20, 62, 3),
            CareerPhase("veteran", "Veteran", 12, 80, 54, 6),
        };

        var rewardTables = new[]
        {
            RewardTable("local", "local", 12, 8, 16, 18, 25, 40, 50, 4),
            RewardTable("national", "national", 20, 12, 22, 22, 28, 50, 60, 7),
            RewardTable("continental", "continental", 30, 18, 32, 28, 36, 70, 85, 10),
            RewardTable("world", "world", 44, 24, 46, 34, 42, 90, 110, 14),
        };

        var catalog = AssetDatabase.LoadAssetAtPath<GameDataCatalog>(CatalogPath);
        if (catalog == null)
        {
            catalog = ScriptableObject.CreateInstance<GameDataCatalog>();
            AssetDatabase.CreateAsset(catalog, CatalogPath);
        }

        catalog.disciplines = disciplines;
        catalog.equipment = equipment;
        catalog.sponsors = sponsors;
        catalog.weather = weather;
        catalog.achievements = achievements;
        catalog.opponents = opponents;
        catalog.meets = meets;
        catalog.stadiumTiers = stadiumTiers;
        catalog.careerPhases = careerPhases;
        catalog.rewardTables = rewardTables;
        EditorUtility.SetDirty(catalog);
        AssetDatabase.SaveAssets();
        AssetDatabase.Refresh();
        Debug.Log("RunCyra game data catalog setup complete");
    }

    private static DisciplineData Discipline(string eventName, string label, string family, float displayDistance, float trackDistance, float baseDuration, float strideFrequency, float strideLength, float leanDegrees, bool hurdles, int hurdleCount, float splitInterval, string cue)
    {
        var asset = EnsureAsset<DisciplineData>($"{DataRoot}/Discipline_{label}.asset");
        asset.eventName = eventName;
        asset.label = label;
        asset.family = family;
        asset.displayDistance = displayDistance;
        asset.trackDistance = trackDistance;
        asset.baseDuration = baseDuration;
        asset.strideFrequency = strideFrequency;
        asset.strideLength = strideLength;
        asset.leanDegrees = leanDegrees;
        asset.hurdles = hurdles;
        asset.hurdleCount = hurdleCount;
        asset.splitIntervalMeters = splitInterval;
        asset.cue = cue;
        asset.supportsWindRecord = !hurdles || displayDistance <= 200f;
        asset.laneStagger = displayDistance >= 200f ? 6f : 0f;
        EditorUtility.SetDirty(asset);
        return asset;
    }

    private static EquipmentData Equipment(string itemId, string displayName, string category, string rarity, Color color, float timeBonus, float start, float topSpeed, float fatigue, float reaction, float wetGrip, bool cosmeticOnly)
    {
        var asset = EnsureAsset<EquipmentData>($"{DataRoot}/Equipment_{itemId}.asset");
        asset.itemId = itemId;
        asset.displayName = displayName;
        asset.category = category;
        asset.rarity = rarity;
        asset.kitColor = color;
        asset.timeBonusSeconds = timeBonus;
        asset.startBonus = start;
        asset.topSpeedBonus = topSpeed;
        asset.fatigueResistanceBonus = fatigue;
        asset.reactionStabilityBonus = reaction;
        asset.wetGripBonus = wetGrip;
        asset.cosmeticOnly = cosmeticOnly;
        EditorUtility.SetDirty(asset);
        return asset;
    }

    private static SponsorData Sponsor(string id, string name, int level, int fans, int prestige, int coins, int fanBonus, float timeBonus, Color color, string clause)
    {
        var asset = EnsureAsset<SponsorData>($"{DataRoot}/Sponsor_{id}.asset");
        asset.sponsorId = id;
        asset.displayName = name;
        asset.sponsorLevel = level;
        asset.requiredFans = fans;
        asset.requiredPrestige = prestige;
        asset.coinRewardBonus = coins;
        asset.fanRewardBonus = fanBonus;
        asset.timeBonusSeconds = timeBonus;
        asset.brandColor = color;
        asset.performanceClause = clause;
        EditorUtility.SetDirty(asset);
        return asset;
    }

    private static WeatherData Weather(string id, string name, Color fog, Color ambient, float fogDensity, float penalty, float smoothness, bool rain, bool cold, bool heat)
    {
        var asset = EnsureAsset<WeatherData>($"{DataRoot}/Weather_{id}.asset");
        asset.weatherId = id;
        asset.displayName = name;
        asset.fogColor = fog;
        asset.ambientColor = ambient;
        asset.fogDensity = fogDensity;
        asset.timePenaltySeconds = penalty;
        asset.trackSmoothness = smoothness;
        asset.enablesRainParticles = rain;
        asset.enablesColdBreath = cold;
        asset.enablesHeatHaze = heat;
        EditorUtility.SetDirty(asset);
        return asset;
    }

    private static AchievementData Achievement(string id, string label, string reward, int prestige, int fans, string hint)
    {
        var asset = EnsureAsset<AchievementData>($"{DataRoot}/Achievement_{id}.asset");
        asset.achievementId = id;
        asset.label = label;
        asset.rewardItemId = reward;
        asset.prestigeReward = prestige;
        asset.fanReward = fans;
        asset.unlockHint = hint;
        EditorUtility.SetDirty(asset);
        return asset;
    }

    private static OpponentProfileData Opponent(string id, string name, float reaction, float acceleration, float maxSpeed, float endurance, float pressure, Color color, string cue)
    {
        var asset = EnsureAsset<OpponentProfileData>($"{DataRoot}/Opponent_{id}.asset");
        asset.opponentId = id;
        asset.displayName = name;
        asset.reactionSkill = reaction;
        asset.accelerationSkill = acceleration;
        asset.maxSpeedSkill = maxSpeed;
        asset.enduranceSkill = endurance;
        asset.pressureSkill = pressure;
        asset.kitColor = color;
        asset.tacticalCue = cue;
        EditorUtility.SetDirty(asset);
        return asset;
    }

    private static MeetData Meet(string id, string name, string tier, string eventName, bool heats, bool semis, bool final, int prestigeRequired, int fansRequired, int coins, int fans, int prestige)
    {
        var asset = EnsureAsset<MeetData>($"{DataRoot}/Meet_{id}.asset");
        asset.meetId = id;
        asset.displayName = name;
        asset.tier = tier;
        asset.eventName = eventName;
        asset.hasHeats = heats;
        asset.hasSemifinals = semis;
        asset.hasFinal = final;
        asset.entryPrestigeRequired = prestigeRequired;
        asset.entryFansRequired = fansRequired;
        asset.baseCoinReward = coins;
        asset.baseFanReward = fans;
        asset.basePrestigeReward = prestige;
        EditorUtility.SetDirty(asset);
        return asset;
    }

    private static StadiumTierData StadiumTier(string id, string name, int level, int prestige, int fans, string atmosphere)
    {
        var asset = EnsureAsset<StadiumTierData>($"{DataRoot}/StadiumTier_{id}.asset");
        asset.tierId = id;
        asset.displayName = name;
        asset.tierLevel = level;
        asset.prestigeRequired = prestige;
        asset.fanRequired = fans;
        asset.atmosphere = atmosphere;
        EditorUtility.SetDirty(asset);
        return asset;
    }

    private static CareerPhaseData CareerPhase(string id, string name, int prestige, int races, int loadCap, int recoveryBonus)
    {
        var asset = EnsureAsset<CareerPhaseData>($"{DataRoot}/CareerPhase_{id}.asset");
        asset.phaseId = id;
        asset.displayName = name;
        asset.minimumPrestige = prestige;
        asset.minimumRaces = races;
        asset.trainingLoadCap = loadCap;
        asset.recoveryBonus = recoveryBonus;
        EditorUtility.SetDirty(asset);
        return asset;
    }

    private static RewardTableData RewardTable(string id, string meetTier, int participationCoins, int podiumBonus, int winBonus, int personalBestBonus, int challengeCoinBonus, int challengeFanBonus, int challengeSeasonBonus, int roundAdvanceCoinBonus)
    {
        var asset = EnsureAsset<RewardTableData>($"{DataRoot}/RewardTable_{id}.asset");
        asset.rewardTableId = id;
        asset.meetTier = meetTier;
        asset.participationCoins = participationCoins;
        asset.podiumBonus = podiumBonus;
        asset.winBonus = winBonus;
        asset.personalBestBonus = personalBestBonus;
        asset.dailyChallengeCoinBonus = challengeCoinBonus;
        asset.dailyChallengeFanBonus = challengeFanBonus;
        asset.dailyChallengeSeasonScoreBonus = challengeSeasonBonus;
        asset.roundAdvanceCoinBonus = roundAdvanceCoinBonus;
        EditorUtility.SetDirty(asset);
        return asset;
    }

    private static T EnsureAsset<T>(string path) where T : ScriptableObject
    {
        var asset = AssetDatabase.LoadAssetAtPath<T>(path);
        if (asset != null)
        {
            return asset;
        }

        asset = ScriptableObject.CreateInstance<T>();
        AssetDatabase.CreateAsset(asset, path);
        return asset;
    }
}
