using System;
using UnityEngine;

[Serializable]
public class DisciplinePhaseTuning
{
    public float reactionPhase = 0.06f;
    public float drivePhase = 0.18f;
    public float transitionPhase = 0.42f;
    public float maxVelocityPhase = 0.72f;
    public float speedEndurancePhase = 0.90f;
    public float fatigueIntensity = 0.35f;
    public float finishLeanBonus = 0.02f;
}

[Serializable]
public class DisciplineAiTuning
{
    public float laneBiasStrength = 0.015f;
    public float variance = 0.025f;
    public float pressureAmplifier = 0.02f;
    public float falseStartRisk = 0.015f;
}

[Serializable]
public class DisciplineInputModel
{
    public float perfectWindow    = 0.075f;
    public float goodWindow       = 0.18f;
    public float penaltyBlend     = 0.40f;
    public float comboBoostSeconds= 0.22f;
    public bool  requiresFinishLean = true;
    public bool  hasHurdleInput   = false;  // 100mH/110mH/400mH: hold-release clearance mechanic
    public bool  hasLaneChange    = false;  // 800m/1500m: swipe lane-change input
    public bool  hasApproachPhase = false;  // LongJump/TripleJump: runway approach phase
    public bool  hasTriplePhases  = false;  // TripleJump: hop + step + jump phases
    public bool  hasVerticalJumpPhase = false; // HighJump/PoleVault: plant, arch & kick phases
    public bool  hasThrowAimPhase = false;     // Javelin/ShotPut: power & angle gauge release
    public bool  hasAlternatingLegs = false;   // Sprint cadence: left/right alternating inputs
    public bool  hasRelayExchange   = false;   // 4x100m/4x400m: baton handoff zone timing
}

[CreateAssetMenu(menuName = "RunCyra/Game Data/Discipline")]
public class DisciplineData : ScriptableObject
{
    public string eventName = "100m";
    public string label = "100m";
    public string family = "sprint";
    public float displayDistance = 100f;
    public float trackDistance = 58f;
    public float baseDuration = 10.20f;
    public float strideFrequency = 12.6f;
    public float strideLength = 1.0f;
    public float leanDegrees = 13f;
    public bool hurdles;
    public int hurdleCount;
    public bool isFieldEvent = false;   // true for Long Jump, Triple Jump (distance in metres; higher=better)
    public bool windSensitive = true;
    public bool supportsWindRecord = true;
    public float splitIntervalMeters = 10f;
    public float laneStagger;
    public float reactionWeight = 1f;
    public float fatigueWeight = 0.35f;
    public string cue = "Drive, lift, relax";
    public DisciplinePhaseTuning phaseTuning = new DisciplinePhaseTuning();
    public DisciplineAiTuning aiTuning = new DisciplineAiTuning();
    public DisciplineInputModel inputModel = new DisciplineInputModel();
}

[CreateAssetMenu(menuName = "RunCyra/Game Data/Equipment")]
public class EquipmentData : ScriptableObject
{
    public string itemId = "kit_pro_circuit";
    public string displayName = "Pro Circuit Kit";
    public string category = "kit";
    public string rarity = "rare";
    public Color kitColor = new Color(0.08f, 0.82f, 0.98f, 1f);
    public float timeBonusSeconds     = -0.06f;  // track events: negative = faster (seconds)
    public float distanceBonusMetres  = 0f;       // field events (LJ/TJ): positive = farther (metres)
    public float startBonus;
    public float topSpeedBonus;
    public float fatigueResistanceBonus;
    public float reactionStabilityBonus;
    public float wetGripBonus;
    public bool cosmeticOnly;
}

[CreateAssetMenu(menuName = "RunCyra/Game Data/Sponsor")]
public class SponsorData : ScriptableObject
{
    public string sponsorId = "sponsor_local_deal";
    public string displayName = "Local Sponsor";
    public int sponsorLevel = 1;
    public int requiredFans;
    public int requiredPrestige = 3;
    public int coinRewardBonus = 6;
    public int fanRewardBonus = 12;
    public float timeBonusSeconds = -0.035f;
    public Color brandColor = new Color(0.18f, 0.70f, 0.95f, 1f);
    public string performanceClause = "Set a PR this week";
}

[CreateAssetMenu(menuName = "RunCyra/Game Data/Weather")]
public class WeatherData : ScriptableObject
{
    public string weatherId = "clear";
    public string displayName = "Clear";
    public Color fogColor = new Color(0.64f, 0.79f, 0.86f, 1f);
    public Color ambientColor = new Color(0.56f, 0.60f, 0.64f, 1f);
    public float fogDensity = 0.0045f;
    public float timePenaltySeconds;
    public float trackSmoothness = 0.42f;
    public bool enablesRainParticles;
    public bool enablesColdBreath;
    public bool enablesHeatHaze;
}

[CreateAssetMenu(menuName = "RunCyra/Game Data/Achievement")]
public class AchievementData : ScriptableObject
{
    public string achievementId = "first_race";
    public string label = "First official race";
    public string rewardItemId = string.Empty;
    public int prestigeReward;
    public int fanReward;
    public string unlockHint = "Run an official race.";
}

[CreateAssetMenu(menuName = "RunCyra/Game Data/Opponent Profile")]
public class OpponentProfileData : ScriptableObject
{
    public string opponentId = "fast_starter";
    public string displayName = "Fast Starter";
    public float reactionSkill = 0.86f;
    public float accelerationSkill = 0.82f;
    public float maxSpeedSkill = 0.74f;
    public float enduranceSkill = 0.68f;
    public float pressureSkill = 0.70f;
    public Color kitColor = new Color(0.90f, 0.24f, 0.20f, 1f);
    public string tacticalCue = "Explodes from blocks, fades late.";
}

[CreateAssetMenu(menuName = "RunCyra/Game Data/Meet")]
public class MeetData : ScriptableObject
{
    public string meetId = "local_opener";
    public string displayName = "Local Opener";
    public string tier = "local";
    public string eventName = "100m";
    public bool hasHeats;
    public bool hasSemifinals;
    public bool hasFinal = true;
    public int entryPrestigeRequired;
    public int entryFansRequired;
    public int baseCoinReward = 30;
    public int baseFanReward = 18;
    public int basePrestigeReward = 1;
}

[CreateAssetMenu(menuName = "RunCyra/Game Data/Stadium Tier")]
public class StadiumTierData : ScriptableObject
{
    public string tierId = "local";
    public string displayName = "Local Track";
    public int tierLevel = 1;
    public int prestigeRequired;
    public int fanRequired;
    public string atmosphere = "dusk";
}

[CreateAssetMenu(menuName = "RunCyra/Game Data/Career Phase")]
public class CareerPhaseData : ScriptableObject
{
    public string phaseId = "junior";
    public string displayName = "Junior";
    public int minimumPrestige;
    public int minimumRaces;
    public int trainingLoadCap = 45;
    public int recoveryBonus = 4;
}

[CreateAssetMenu(menuName = "RunCyra/Game Data/Reward Table")]
public class RewardTableData : ScriptableObject
{
    public string rewardTableId = "default";
    public string meetTier = "local";
    public int participationCoins = 12;
    public int podiumBonus = 8;
    public int winBonus = 16;
    public int personalBestBonus = 18;
    public int dailyChallengeCoinBonus = 25;
    public int dailyChallengeFanBonus = 40;
    public int dailyChallengeSeasonScoreBonus = 50;
    public int roundAdvanceCoinBonus = 6;
}

[CreateAssetMenu(menuName = "RunCyra/Game Data/Catalog")]
public class GameDataCatalog : ScriptableObject
{
    public DisciplineData[] disciplines = Array.Empty<DisciplineData>();
    public EquipmentData[] equipment = Array.Empty<EquipmentData>();
    public SponsorData[] sponsors = Array.Empty<SponsorData>();
    public WeatherData[] weather = Array.Empty<WeatherData>();
    public AchievementData[] achievements = Array.Empty<AchievementData>();
    public OpponentProfileData[] opponents = Array.Empty<OpponentProfileData>();
    public MeetData[] meets = Array.Empty<MeetData>();
    public StadiumTierData[] stadiumTiers = Array.Empty<StadiumTierData>();
    public CareerPhaseData[] careerPhases = Array.Empty<CareerPhaseData>();
    public RewardTableData[] rewardTables = Array.Empty<RewardTableData>();

    public DisciplineData FindDiscipline(string eventName)
    {
        eventName ??= string.Empty;

        // Pass 1: exact match on eventName or label (avoids "100m" matching "100m Hurdles")
        for (var i = 0; i < disciplines.Length; i++)
        {
            var discipline = disciplines[i];
            if (discipline == null) continue;
            if (string.Equals(discipline.eventName, eventName, StringComparison.OrdinalIgnoreCase) ||
                string.Equals(discipline.label,     eventName, StringComparison.OrdinalIgnoreCase))
                return discipline;
        }

        // Pass 2: fuzzy — searched name contains the discipline's identifier
        for (var i = 0; i < disciplines.Length; i++)
        {
            var discipline = disciplines[i];
            if (discipline == null) continue;
            if (eventName.IndexOf(discipline.eventName, StringComparison.OrdinalIgnoreCase) >= 0 ||
                eventName.IndexOf(discipline.label,     StringComparison.OrdinalIgnoreCase) >= 0)
                return discipline;
        }

        return disciplines.Length > 0 ? disciplines[0] : null;
    }

    public EquipmentData FindEquipment(string itemId)
    {
        itemId ??= string.Empty;
        for (var i = 0; i < equipment.Length; i++)
        {
            if (equipment[i] != null && string.Equals(equipment[i].itemId, itemId, StringComparison.OrdinalIgnoreCase))
            {
                return equipment[i];
            }
        }

        return null;
    }

    public WeatherData FindWeather(string weatherId)
    {
        weatherId ??= string.Empty;
        for (var i = 0; i < weather.Length; i++)
        {
            if (weather[i] != null && string.Equals(weather[i].weatherId, weatherId, StringComparison.OrdinalIgnoreCase))
            {
                return weather[i];
            }
        }

        return null;
    }

    public MeetData FindMeet(string meetId)
    {
        meetId ??= string.Empty;
        for (var i = 0; i < meets.Length; i++)
        {
            if (meets[i] != null && string.Equals(meets[i].meetId, meetId, StringComparison.OrdinalIgnoreCase))
            {
                return meets[i];
            }
        }

        // No match → null. Returning meets[0] here was a real bug: an unknown meet id (e.g. a
        // rotation slot not present in the catalog) would resolve to the first meet, pass its
        // entry check, and make CareerProgressionService.ResolveMeetIdForWeek "book" a meet that
        // doesn't exist. Callers already null-check the result.
        return null;
    }

    public CareerPhaseData FindCareerPhase(string phaseId)
    {
        phaseId ??= string.Empty;
        for (var i = 0; i < careerPhases.Length; i++)
        {
            if (careerPhases[i] != null && string.Equals(careerPhases[i].phaseId, phaseId, StringComparison.OrdinalIgnoreCase))
            {
                return careerPhases[i];
            }
        }

        return careerPhases.Length > 0 ? careerPhases[0] : null;
    }

    public StadiumTierData FindStadiumTier(string tierId)
    {
        tierId ??= string.Empty;
        for (var i = 0; i < stadiumTiers.Length; i++)
        {
            if (stadiumTiers[i] != null && string.Equals(stadiumTiers[i].tierId, tierId, StringComparison.OrdinalIgnoreCase))
            {
                return stadiumTiers[i];
            }
        }

        return stadiumTiers.Length > 0 ? stadiumTiers[0] : null;
    }

    public RewardTableData FindRewardTable(string rewardTableIdOrTier)
    {
        rewardTableIdOrTier ??= string.Empty;
        for (var i = 0; i < rewardTables.Length; i++)
        {
            var table = rewardTables[i];
            if (table == null)
            {
                continue;
            }

            if (string.Equals(table.rewardTableId, rewardTableIdOrTier, StringComparison.OrdinalIgnoreCase) ||
                string.Equals(table.meetTier, rewardTableIdOrTier, StringComparison.OrdinalIgnoreCase))
            {
                return table;
            }
        }

        return rewardTables.Length > 0 ? rewardTables[0] : null;
    }

    public RewardTableData DefaultRewardTable()
    {
        return rewardTables.Length > 0 ? rewardTables[0] : null;
    }
}
