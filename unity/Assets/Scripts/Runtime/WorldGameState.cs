using System;
using System.Collections.Generic;

[Serializable]
public class SeasonCalendarEntry
{
    public int week = 1;
    public string meetId = "local_opener";
    public string eventName = "100m";
    public string round = "training";
    public bool completed;
}

[Serializable]
public class WorldRaceHistoryEntry
{
    public string meetId = string.Empty;
    public string round = "final";
    public string eventName = "100m";
    public int laneAssignment = 4;
    public float finishTime;
    public bool windLegal = true;
    public bool personalBest;
    public int season = 1;
    public int week = 1;
    // Extended fields (populated by StadiumRaceController via RecordRaceHistory)
    public int  place         = 1;
    public int  fansGained    = 0;
    public int  coinsGained   = 0;
    public int  xpGained      = 0;
    public int  rankingPoints = 0;
    public long timestampUtcMs = 0;   // Unix ms for display sorting
}

[Serializable]
public class WorldGameState
{
    public int saveVersion = 7;
    public string athleteName = "Athlete";
    public string focusEvent = "100m";
    public string raceStrategy = "Balanced";
    public string runnerGender = "male";
    public string runnerKitKey = "aurora";
    public int runnerKitColorValue = unchecked((int)0xFF2ED6FF);
    public string runnerBodyType = "sprinter";
    public int runnerSkinToneIndex = 1;
    public string runnerHairStyle = "short";
    public int runnerHairColorValue = unchecked((int)0xFF2A211B);
    public int runnerSpikeColorValue = unchecked((int)0xFFF3F5F7);
    public int runnerBibNumber = 214;
    public float runnerHeightScale = 1.0f;
    public int season = 1;
    public int seasonWeek = 1;
    public int energy = 62;
    public int morale = 58;
    public int form = 54;
    public int prestige = 0;
    public int fans = 0;
    public int coins = 0;
    public int racesRun = 0;
    public int personalBestsSet = 0;
    public int raceWins = 0;
    public int podiumFinishes = 0;
    public int goldMedals = 0;
    public int silverMedals = 0;
    public int bronzeMedals = 0;
    public int stadiumTier = 1;
    public int sponsorLevel = 0;
    public int labLevel = 1;
    public int gymLevel = 1;
    public int recoveryLevel = 1;
    public int coachOfficeLevel = 1;
    public int nutritionCenterLevel = 1;
    public int travelOfficeLevel = 1;
    public int mediaCenterLevel = 1;
    public int seasonScore = 0;
    public int nationalRank = 999;
    public int worldRank = 9999;
    public int championshipRound = 0;
    public int meetsCompletedThisSeason = 0;
    public int challengeStreak = 0;
    public string dailyChallengeEvent = "100m";
    public float dailyChallengeTarget = 0f;     // initialised gender-aware in WorldGameStateStore.EnsureDefaults
    public bool dailyChallengeCompleted = false;
    public string lastCoachTip = string.Empty;
    public int lastRacePlace = 0;
    public bool tutorialSeen = false;
    public int qualityPreset = 1;
    public string currentWeather = "clear";
    public float currentWind = 0f;
    public string initialAtmosphere = "dusk";
    public string selectedZone = "stadium";
    public int speed = 50;
    public int acceleration = 50;
    public int endurance = 50;
    public int technique = 50;
    public int reaction = 50;
    public int mental = 50;
    public int recovery = 50;
    public int strength = 50;
    public int injuryRisk = 8;
    public int trainingStreak = 0;   // consecutive hard training sessions (no rest day)
    public string careerPhase = "junior";
    public string nextMeetId = "local_opener";
    public string activeMeetId = "local_opener";
    public string activeRound = "training";
    public int laneAssignment = 4;
    public string currentContractId = string.Empty;
    public int trainingLoad = 24;
    public string injuryStatus = "healthy";
    public List<WorldInventoryEntry> inventory = new List<WorldInventoryEntry>();
    public List<WorldPersonalRecordEntry> personalRecords = new List<WorldPersonalRecordEntry>();
    public List<WorldAchievementEntry> achievements = new List<WorldAchievementEntry>();
    public List<WorldRaceResultEntry> recentResults = new List<WorldRaceResultEntry>();
    public List<SeasonCalendarEntry> seasonCalendar = new List<SeasonCalendarEntry>();
    public List<WorldRaceHistoryEntry> raceHistoryV2 = new List<WorldRaceHistoryEntry>();
    public List<string> unlockedTalents = new List<string>();

    public bool isPro = false;
    public float todayCalories = 0f;
    public float todayDistanceKm = 0f;
    public int pendingSponsorCoins = 0;
    public int pendingEnergyRestored = 0;
    public string activeSponsorshipId = string.Empty;
    public float weeklyAccumulatedKm = 0f;
    // How much of weeklyAccumulatedKm has already been converted into training stimulus.
    // Lets TrainingStimulusService process only the *new* real-world distance each sync,
    // so repeated syncs in the same week never double-reward. Resets when the week rolls over.
    public float trainingProcessedWeeklyKm = 0f;
    // Day the sponsor reward was last credited, and how much of that day's total
    // has already been paid out. pendingSponsorCoins is a running total for the
    // day, not a delta, so crediting it unconditionally paid the same workouts
    // again on every bootstrap — and the bridge bootstraps several times per
    // world entry plus on every app resume. Same idea as
    // trainingProcessedWeeklyKm above, applied to coins and energy.
    public string sponsorCreditedDayKey = string.Empty;
    public int sponsorCreditedCoins = 0;
    public int sponsorCreditedEnergy = 0;
    public List<WorldActiveSkillEntry> activeSkills = new List<WorldActiveSkillEntry>();

    public int rnaShards = 12;
    public int glycogenCores = 4;
    public int talentPoints = 16;
    public int actn3Level = 1;
    public int pparLevel = 1;
    public int mct1Level = 1;
    public int aceLevel = 1;
    public int mstnLevel = 1;

    // Active decathlon / heptathlon, persisted across sessions. Null when no combined event is in
    // progress. Driven by CombinedEventOrchestrator.
    public CombinedEventSession combinedEventSession;
    public List<CombinedEventAiService.AiCompetitor> combinedEventRivals;

    // Active 4×100 m relay, persisted across sessions. Null when no relay is in
    // progress. Driven by RelayRaceOrchestrator.
    public RelayRaceSession relaySession;
    public string coachPersona = "DataNerd";
}

[Serializable]
public class WorldInventoryEntry
{
    public string itemId = string.Empty;
    public int quantity = 0;
}

[Serializable]
public class WorldActiveSkillEntry
{
    public string skillId = string.Empty;
}

[Serializable]
public class WorldPersonalRecordEntry
{
    public string eventName    = string.Empty;
    public float  bestTime     = -1f;   // all-time PB (seconds for track; metres for field events)
    public float  bestReaction = -1f;
    public float  peakSpeed    = 0f;
    public int    bestCombo    = 0;

    // Season tracking — populated when a new PB is set
    public int    pbSeason     = 0;     // season number when all-time PB was set (0 = unset)
    public int    pbWeek       = 0;     // season week when all-time PB was set

    // Season best — resets at start of each new season
    public float  seasonBest   = -1f;   // best this season (same unit as bestTime)
    public int    seasonBestIn = 0;     // season number for the seasonBest value
}

[Serializable]
public class WorldAchievementEntry
{
    public string achievementId = string.Empty;
    public string label = string.Empty;
    public int unlockedSeason = 1;
    public int unlockedWeek = 1;
}

[Serializable]
public class WorldRaceResultEntry
{
    public string eventName = string.Empty;
    public float finishTime = 0f;
    public int place = 0;
    public float wind = 0f;
    public string weather = "clear";
    public bool personalBest = false;
    public bool windLegal = true;
    public int season = 1;
    public int week = 1;
}
