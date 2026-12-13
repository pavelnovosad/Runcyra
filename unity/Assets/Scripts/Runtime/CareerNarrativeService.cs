using System;
using System.Collections.Generic;
using UnityEngine;

/// Generates narrative beats and contextual copy for the career layer.
/// Covers items 801-900 of the RunCyra upgrade plan.
public static class CareerNarrativeService
{
    // ── NARRATIVE MOMENT ─────────────────────────────────────────────────────

    public class NarrativeMoment
    {
        public string type = string.Empty;
        public string headline = string.Empty;
        public string body = string.Empty;
        public string ctaLabel = string.Empty;

        /// One of: stadium/lab/shop/museum/gym/recovery/coach/nutrition/travel/media
        public string ctaZone = "stadium";
        public Color accentColor = RunCyraDesignSystem.BroadcastPrimary;

        /// Priority 0 (lowest) to 10 (highest).
        public int priority = 5;
    }

    // ── PUBLIC API ────────────────────────────────────────────────────────────

    /// Returns a narrative moment for a meet invitation. Tier drives the headline.
    public static NarrativeMoment GetMeetInvitationNarrative(WorldGameState state, MeetData meet)
    {
        if (state == null || meet == null)
        {
            return BuildFallback("MEET INVITATION", "A competition has opened up.", "stadium");
        }

        var (headline, body, color) = meet.tier?.ToLowerInvariant() switch
        {
            "diamond" => (
                "DIAMOND LEAGUE — ELITE INVITATION",
                $"The Diamond League has come calling, {state.athleteName}. " +
                $"{meet.displayName} — the finest athletes on earth, every lane elite. " +
                $"Season {state.season}, Week {state.seasonWeek}.",
                RunCyraDesignSystem.MeetTierDiamond),
            "world" => (
                "WORLD CHAMPIONSHIP — THE BIGGEST STAGE",
                $"You have earned a place on the world stage, {state.athleteName}. " +
                $"{meet.displayName} awaits — every lane is occupied by the planet's finest. " +
                $"Season {state.season}, Week {state.seasonWeek}.",
                RunCyraDesignSystem.MeetTierWorld),
            "continental" => (
                "CONTINENTAL CHAMPIONSHIP — ELITE INVITATION",
                $"Continental selection has recognised your performances, {state.athleteName}. " +
                $"{meet.displayName} is your chance to compete against the region's best. " +
                $"Season {state.season}, Week {state.seasonWeek}.",
                RunCyraDesignSystem.MeetTierContinental),
            "national" => (
                "NATIONAL SELECTION EVENT — YOU'VE BEEN NOTICED",
                $"Your results have put you on the national radar, {state.athleteName}. " +
                $"{meet.displayName} is a selection trial — perform and doors open. " +
                $"Season {state.season}, Week {state.seasonWeek}.",
                RunCyraDesignSystem.MeetTierNational),
            "regional" => (
                "REGIONAL OPEN — RAISE YOUR PROFILE",
                $"The regional circuit has you on the start list, {state.athleteName}. " +
                $"{meet.displayName} is your chance to move up. " +
                $"Season {state.season}, Week {state.seasonWeek}.",
                RunCyraDesignSystem.MeetTierRegional),
            _ => (
                "LOCAL CIRCUIT OPEN — REGISTER NOW",
                $"The local circuit is running this week, {state.athleteName}. " +
                $"{meet.displayName} is your proving ground. Get on the start list. " +
                $"Season {state.season}, Week {state.seasonWeek}.",
                RunCyraDesignSystem.MeetTierLocal),
        };

        return new NarrativeMoment
        {
            type = "meet_invitation",
            headline = headline,
            body = body,
            ctaLabel = "Register",
            ctaZone = "travel",
            accentColor = color,
            priority = meet.tier?.ToLowerInvariant() switch { "diamond" => 10, "world" => 9, "continental" => 8, "national" => 7, "regional" => 6, _ => 5 },
        };
    }

    /// Returns a narrative moment for a sponsor contract signing.
    public static NarrativeMoment GetContractSigningNarrative(WorldGameState state, SponsorData sponsor)
    {
        if (state == null || sponsor == null)
        {
            return BuildFallback("CONTRACT SIGNED", "A new sponsor deal is in place.", "shop");
        }

        var body = $"{sponsor.displayName} has signed you up, {state.athleteName}. " +
                   $"Your kit carries their brand from Week {state.seasonWeek} onward. " +
                   $"Performance clause: {sponsor.performanceClause}. " +
                   $"Deliver and the rewards stack — fail to meet the clause and bonuses pause for the week.";

        return new NarrativeMoment
        {
            type = "contract_signing",
            headline = $"DEAL SIGNED — {sponsor.displayName.ToUpper()} IS ON BOARD",
            body = body,
            ctaLabel = "View Contract",
            ctaZone = "shop",
            accentColor = sponsor.brandColor,
            priority = 6,
        };
    }

    /// Returns a narrative moment when a fan milestone is reached, or null if no milestone applies.
    /// Uses an inventory watermark key "fans_milestone_notified" to fire once per crossed threshold.
    /// Side-effect: updates the watermark in state.inventory so the same milestone doesn't re-fire.
    public static NarrativeMoment GetFanMilestoneNarrative(WorldGameState state)
    {
        if (state == null) return null;

        // Ordered ascending — highest crossed threshold that hasn't been notified yet wins.
        var milestones = new[]
        {
            (threshold: 100,   headline: "FIRST FANS",
             body: $"Your first hundred fans, {state.athleteName}. " +
                   "It starts here — every champion built this from scratch."),
            (threshold: 500,   headline: "FIVE HUNDRED SUPPORTERS",
             body: $"Five hundred fans are cheering you on, {state.athleteName}. " +
                   "Word is spreading about the athlete from the local circuit."),
            (threshold: 1000,  headline: "GENUINE FANBASE",
             body: $"A thousand fans. The crowd reaction when you step on the track is real, {state.athleteName}. " +
                   "Your name is becoming known."),
            (threshold: 2500,  headline: "GROWING FOLLOWING",
             body: $"2,500 supporters are in your corner, {state.athleteName}. " +
                   "The stands fill a little more each time you race."),
            (threshold: 5000,  headline: "FIVE THOUSAND FANS",
             body: $"Five thousand fans are tracking every race, {state.athleteName}. " +
                   "Your profile is rising fast — world-circuit sponsors are paying attention."),
            (threshold: 10000, headline: "TEN THOUSAND STRONG",
             body: $"10,000 people are following your career, {state.athleteName}. " +
                   "You have become a genuine attraction. Sponsors are watching. " +
                   "The media wants time. The crowd knows your name."),
        };

        // Read the highest milestone already notified (stored as inventory watermark)
        int notified = GetInventoryVal(state, "fans_milestone_notified");

        // Find the highest threshold crossed but not yet notified
        int newThreshold = 0;
        string headline  = string.Empty;
        string body      = string.Empty;
        foreach (var m in milestones)
        {
            if (state.fans >= m.threshold && m.threshold > notified)
            {
                newThreshold = m.threshold;
                headline     = m.headline;
                body         = m.body;
            }
        }

        if (newThreshold == 0) return null;

        // Advance watermark so this milestone doesn't fire again
        SetInventoryVal(state, "fans_milestone_notified", newThreshold);

        return new NarrativeMoment
        {
            type     = "fan_milestone",
            headline = headline,
            body     = body,
            ctaLabel = "Share Moment",
            ctaZone  = "media",
            accentColor = RunCyraDesignSystem.BroadcastPrimary,
            priority = 7,
        };
    }

    // ── Inventory helpers (mirrors the pattern used elsewhere in the service layer) ──
    private static int GetInventoryVal(WorldGameState state, string key)
    {
        foreach (var e in state.inventory)
            if (e.itemId == key) return e.quantity;
        return 0;
    }

    private static void SetInventoryVal(WorldGameState state, string key, int value)
    {
        foreach (var e in state.inventory)
        {
            if (e.itemId == key) { e.quantity = value; return; }
        }
        state.inventory.Add(new WorldInventoryEntry { itemId = key, quantity = value });
    }

    /// Returns a narrative moment for a track world record (all events except LJ/TJ).
    /// Handles sprint, hurdle, and middle-distance events with correct time formatting.
    public static NarrativeMoment GetTrackWorldRecordNarrative(WorldGameState state,
        string eventName, float finishTime)
    {
        if (state == null)
            return BuildFallback("WORLD RECORD", "A new world record!", "museum");

        string evN        = (eventName ?? string.Empty).ToUpperInvariant();
        bool isFemale     = string.Equals(state.runnerGender, "female", System.StringComparison.OrdinalIgnoreCase);
        bool isMiddleDist = evN == "800M" || evN == "1500M" || finishTime >= 60f;

        string formattedTime = FormatTrackTime(finishTime, isMiddleDist);

        // Reference to the previous WR holder for dramatic context
        // Normalise event name for switch matching (handles "110m Hurdles" → "110M HURDLES" etc.)
        string evNorm2 = eventName?.ToUpperInvariant().Replace(" ", "") ?? string.Empty;
        string wrHolder = (evNorm2, isFemale) switch
        {
            // Sprints
            ("100M",   false) => "Usain Bolt's 9.58 s",
            ("100M",   true)  => "Florence Griffith-Joyner's 10.49 s",
            ("200M",   false) => "Usain Bolt's 19.19 s",
            ("200M",   true)  => "Florence Griffith-Joyner's 21.34 s",
            ("400M",   false) => "Wayde van Niekerk's 43.03 s",
            ("400M",   true)  => "Marita Koch's 47.60 s",
            ("60M",    false) => "Christian Coleman's 6.34 s",
            ("60M",    true)  => "Irina Privalova's 6.92 s",
            // Middle distance
            ("800M",   false) => "David Rudisha's 1:40.91",
            ("800M",   true)  => "Jarmila Kratochvílová's 1:53.28",
            ("1500M",  false) => "Hicham El Guerrouj's 3:26.00",
            ("1500M",  true)  => "Faith Kipyegon's 3:50.07",
            // Hurdles — use normalised no-space forms to catch both "110M HURDLES" and "110MHURDLES"
            ("110MHURDLES",  false) => "Aries Merritt's 12.80 s",
            ("100MHURDLES",  true)  => "Kendra Harrison's 12.12 s",
            ("400MHURDLES",  false) => "Karsten Warholm's 45.94 s",
            ("400MHURDLES",  true)  => "Sydney McLaughlin-Levrone's 50.65 s",
            _                       => "the existing world record",
        };

        return new NarrativeMoment
        {
            type        = "world_record",
            headline    = $"WORLD RECORD — {eventName.ToUpper()} — {formattedTime}",
            body        = $"{state.athleteName} has shattered the record books. " +
                          $"{formattedTime} in the {eventName} — past {wrHolder}. " +
                          $"Season {state.season}, Week {state.seasonWeek}. " +
                          "The athletics world stops. History is rewritten.",
            ctaLabel    = "See Legacy",
            ctaZone     = "museum",
            accentColor = RunCyraDesignSystem.PrestigeGold,
            priority    = 10,
        };
    }

    /// Returns a narrative moment for a new personal best.
    /// For field events (Long Jump / Triple Jump) newTime is distance in metres; for track it is time in seconds.
    public static NarrativeMoment GetPersonalBestNarrative(WorldGameState state, string eventName, float newTime, float prevTime)
    {
        if (state == null)
        {
            return BuildFallback("PERSONAL BEST", "A new personal best has been set.", "lab");
        }

        string evN        = eventName.ToUpperInvariant();
        bool isField      = evN == "LJ" || evN == "LONG JUMP" || evN == "TJ" || evN == "TRIPLE JUMP";
        bool isMiddleDist = !isField && (evN == "800M" || evN == "1500M" || newTime >= 60f);

        // Track: improvement = prevTime - newTime (positive = faster). Field: improvement = newTime - prevTime (positive = farther).
        float improvement = prevTime > 0f ? (isField ? newTime - prevTime : prevTime - newTime) : 0f;
        string fmtNew  = isField ? $"{newTime:0.00}m" : FormatTrackTime(newTime, isMiddleDist);
        string fmtPrev = isField ? $"{prevTime:0.00}m" : FormatTrackTime(prevTime, isMiddleDist);
        string improvementText = improvement > 0f
            ? (isField
                ? $" — {improvement:0.000}m farther than the previous best of {fmtPrev}"
                : $" — {improvement:0.000}s faster than the previous best of {fmtPrev}")
            : " — your first official mark in this event";

        string resultLabel = fmtNew;
        var body = $"{state.athleteName} records {resultLabel} in the {eventName}{improvementText}. " +
                   $"Season {state.season}, Week {state.seasonWeek}. " +
                   "The marks don't lie — this is a new ceiling.";

        return new NarrativeMoment
        {
            type = "personal_best",
            headline = $"PERSONAL BEST — {eventName.ToUpper()} {resultLabel}",
            body = body,
            ctaLabel = "Visit Lab",
            ctaZone = "lab",
            accentColor = RunCyraDesignSystem.BroadcastPrimary,
            priority = 8,
        };
    }

    /// Returns a narrative moment for a podium finish (place 1, 2, or 3).
    public static NarrativeMoment GetPodiumNarrative(WorldGameState state, int place, string meetTier)
    {
        if (state == null)
        {
            return BuildFallback("PODIUM FINISH", "You finished on the podium.", "museum");
        }

        var (headline, body, color) = place switch
        {
            1 => (
                "CHAMPION",
                BuildWinBody(state, meetTier),
                RunCyraDesignSystem.PrestigeGold),
            2 => (
                "SILVER PODIUM",
                BuildPodiumBody(state, 2, meetTier),
                RunCyraDesignSystem.PrestigeSilver),
            _ => (
                "BRONZE PODIUM",
                BuildPodiumBody(state, 3, meetTier),
                RunCyraDesignSystem.PrestigeBronze),
        };

        return new NarrativeMoment
        {
            type = "podium",
            headline = headline,
            body = body,
            ctaLabel = place == 1 ? "Visit Museum" : "Train On",
            ctaZone = place == 1 ? "museum" : "gym",
            accentColor = color,
            priority = place == 1 ? 9 : 7,
        };
    }

    /// Returns an injury risk narrative based on the 5-level canonical grade.
    /// Returns null when status is "healthy".
    public static NarrativeMoment GetInjuryRiskNarrative(WorldGameState state)
    {
        if (state == null || string.Equals(state.injuryStatus, "healthy", StringComparison.OrdinalIgnoreCase))
        {
            return null;
        }

        // Major / career-threatening — urgent halt
        bool severe = string.Equals(state.injuryStatus, "major", StringComparison.OrdinalIgnoreCase)
                   || string.Equals(state.injuryStatus, "career_threatening", StringComparison.OrdinalIgnoreCase);
        if (severe)
        {
            return new NarrativeMoment
            {
                type = "injury_risk_elevated",
                headline = "INJURY RISK — CRITICAL",
                body = $"Warning, {state.athleteName}: your body is at its limit. " +
                       $"Training load is {state.trainingLoad}% and energy reserves are critically low. " +
                       "Racing now risks a serious setback. The recovery centre needs to be your priority — " +
                       "one bad race is not worth missing a month.",
                ctaLabel = "Recovery Now",
                ctaZone = "recovery",
                accentColor = RunCyraDesignSystem.UrgencyHigh,
                priority = 10,
            };
        }

        // Moderate — high caution
        if (string.Equals(state.injuryStatus, "moderate", StringComparison.OrdinalIgnoreCase))
        {
            return new NarrativeMoment
            {
                type = "injury_risk_elevated",
                headline = "INJURY RISK — ELEVATED",
                body = $"Your body is under significant stress, {state.athleteName}. " +
                       $"Training load is {state.trainingLoad}%. " +
                       "Consider a recovery day before your next race — you're close to the limit.",
                ctaLabel = "Recovery Session",
                ctaZone = "recovery",
                accentColor = RunCyraDesignSystem.UrgencyHigh,
                priority = 9,
            };
        }

        // Minor — caution
        return new NarrativeMoment
        {
            type = "injury_risk_managed",
            headline = "INJURY CAUTION — MANAGE YOUR LOAD",
            body = $"Your body is showing strain, {state.athleteName}. " +
                   $"Training load sits at {state.trainingLoad}%. " +
                   "A recovery session will protect your season. Race if you must — but listen to the signals.",
            ctaLabel = "Visit Recovery",
            ctaZone = "recovery",
            accentColor = RunCyraDesignSystem.UrgencyMid,
            priority = 8,
        };
    }

    /// Returns a comeback narrative if eliminated last round but now wins or podiums. Null otherwise.
    public static NarrativeMoment GetComebackNarrative(WorldGameState state, float finishTime, int place)
    {
        if (state == null)
        {
            return null;
        }

        // Requires a recent elimination context: lastRacePlace stored after elimination would be 0
        // We use lastRacePlace == 0 as a sentinel that they were knocked out/did not finish last outing.
        if (state.lastRacePlace != 0)
        {
            return null;
        }

        if (place > 3)
        {
            return null;
        }

        var result  = place == 1 ? "WON" : $"FINISHED P{place}";
        // Use the athlete's focus event to detect field events for unit labelling.
        string focEv = state.focusEvent ?? string.Empty;
        string focEvN = focEv.ToUpperInvariant();
        bool isFieldComeback  = focEvN == "LJ" || focEvN == "LONG JUMP" || focEvN == "TJ" || focEvN == "TRIPLE JUMP";
        bool isMidComeback    = !isFieldComeback && (focEvN == "800M" || focEvN == "1500M" || finishTime >= 60f);
        string resultLabel = isFieldComeback ? $"{finishTime:0.00}m" : FormatTrackTime(finishTime, isMidComeback);
        return new NarrativeMoment
        {
            type = "comeback",
            headline = $"THE COMEBACK — {result}",
            body = $"Written off after last week's exit, {state.athleteName} answers with a {resultLabel} " +
                   $"performance and a place on the podium. " +
                   "This is what champions are made of — not the fall, but the response.",
            ctaLabel = "Keep Pushing",
            ctaZone = "gym",
            accentColor = RunCyraDesignSystem.BroadcastPrimary,
            priority = 8,
        };
    }

    /// Returns an upset-win narrative when a lower-ranked athlete beats better-ranked opponents. Null otherwise.
    public static NarrativeMoment GetUpsetWinNarrative(WorldGameState state, int place, float finishTime)
    {
        if (state == null)
        {
            return null;
        }

        // Upset condition: world rank > 100 (outside top tier) and top-3 finish
        if (state.worldRank <= 100 || place > 3)
        {
            return null;
        }

        var result = place == 1 ? "WINS" : $"PODIUMS AT";
        string focEvU = (state.focusEvent ?? string.Empty).ToUpperInvariant();
        bool isFieldUpset = focEvU == "LJ" || focEvU == "LONG JUMP" || focEvU == "TJ" || focEvU == "TRIPLE JUMP";
        bool isMidUpset   = !isFieldUpset && (focEvU == "800M" || focEvU == "1500M" || finishTime >= 60f);
        string upsetResultLabel = isFieldUpset ? $"{finishTime:0.00}m" : FormatTrackTime(finishTime, isMidUpset);
        return new NarrativeMoment
        {
            type = "upset_win",
            headline = $"THE UPSET — WORLD #{state.worldRank} {result}",
            body = $"World rank #{state.worldRank}. Nobody had {state.athleteName} winning this race. " +
                   $"A {upsetResultLabel} effort changes everything. " +
                   "The rankings are about to move — and the athletics world just noticed.",
            ctaLabel = "See Rankings",
            ctaZone = "media",
            accentColor = RunCyraDesignSystem.PrestigeGold,
            priority = 9,
        };
    }

    /// Returns a world-qualification narrative when worldRank first drops below 24. Null otherwise.
    public static NarrativeMoment GetWorldQualificationNarrative(WorldGameState state)
    {
        if (state == null || state.worldRank >= 24)
        {
            return null;
        }

        return new NarrativeMoment
        {
            type = "world_qualification",
            headline = $"WORLD TOP 24 — QUALIFICATION ACHIEVED",
            body = $"World rank #{state.worldRank}. {state.athleteName} has broken into the global elite. " +
                   "The world championships are now within reach — this is the threshold every professional athlete chases. " +
                   $"Season {state.season} will be remembered.",
            ctaLabel = "View World Rank",
            ctaZone = "media",
            accentColor = RunCyraDesignSystem.MeetTierWorld,
            priority = 10,
        };
    }

    /// Returns an introductory narrative for the current season.
    public static NarrativeMoment GetSeasonIntroNarrative(WorldGameState state)
    {
        if (state == null)
        {
            return BuildFallback("NEW SEASON", "A new season begins.", "stadium");
        }

        var phaseDisplay = GetPhaseDisplayName(state.careerPhase);
        var body = state.season switch
        {
            1 => $"Season 1 begins. {state.athleteName} steps onto the track as a {phaseDisplay} " +
                 $"with everything to prove. Focus event: {state.focusEvent}. " +
                 "Twelve weeks. Build your base, set your first marks, earn your first fans. " +
                 "Every career starts somewhere — this is yours.",
            2 => $"Season 2 opens. {state.athleteName} — now a {phaseDisplay} — returns with experience. " +
                 $"Focus: {state.focusEvent}. Last season's foundations are laid. " +
                 $"You have {state.fans} fans, {state.prestige} prestige, and a clearer picture of where the ceiling is. " +
                 "Raise it.",
            _ => $"Season {state.season}. {phaseDisplay} {state.athleteName} knows this game now. " +
                 $"Focus: {state.focusEvent}. World rank #{state.worldRank}. National rank #{state.nationalRank}. " +
                 "The season is 12 weeks. Set the targets early and go after them.",
        };

        return new NarrativeMoment
        {
            type = "season_intro",
            headline = $"SEASON {state.season} — {state.focusEvent.ToUpper()} CAMPAIGN BEGINS",
            body = body,
            ctaLabel = "Open Calendar",
            ctaZone = "travel",
            accentColor = RunCyraDesignSystem.BroadcastPrimary,
            priority = 6,
        };
    }

    /// Returns a season midpoint narrative for weeks 6-7.
    public static NarrativeMoment GetSeasonMidpointNarrative(WorldGameState state)
    {
        if (state == null)
        {
            return BuildFallback("SEASON MIDPOINT", "The season is at its halfway mark.", "stadium");
        }

        var medalSummary = BuildMedalSummary(state);
        var pbText = state.personalBestsSet > 0
            ? $"{state.personalBestsSet} personal best{(state.personalBestsSet > 1 ? "s" : "")} recorded"
            : "no personal bests yet";
        var rankText = state.worldRank < 9999 ? $"World #{state.worldRank} · National #{state.nationalRank}" : $"National #{state.nationalRank}";

        var body = $"Halfway through Season {state.season}. {state.athleteName} has run {state.racesRun} races — " +
                   $"{medalSummary}, {pbText}. " +
                   $"Season score: {state.seasonScore}. {rankText}. " +
                   "Six weeks remain. The major meets are coming — your season is still being written.";

        return new NarrativeMoment
        {
            type = "season_midpoint",
            headline = $"SEASON {state.season} MIDPOINT — WEEK {state.seasonWeek}",
            body = body,
            ctaLabel = "See Calendar",
            ctaZone = "travel",
            accentColor = RunCyraDesignSystem.BroadcastSecondary,
            priority = 5,
        };
    }

    /// Returns a season finale narrative for week 12.
    public static NarrativeMoment GetSeasonFinaleNarrative(WorldGameState state)
    {
        if (state == null)
        {
            return BuildFallback("SEASON FINALE", "The season is drawing to a close.", "stadium");
        }

        var medalSummary = BuildMedalSummary(state);
        var rankText = state.worldRank < 9999 ? $"World #{state.worldRank} · National #{state.nationalRank}" : $"National #{state.nationalRank}";
        var nextPhaseHint = state.careerPhase switch
        {
            "junior" => "Season 2 brings senior competition — the field gets faster.",
            "senior" => "The professional circuit awaits — prepare accordingly.",
            "pro" => "You are one level from the elite tier. Keep climbing.",
            _ => "The elite stage has no ceiling — push it higher.",
        };

        var body = $"Season {state.season} complete. {state.athleteName} finishes with " +
                   $"{state.racesRun} races, {medalSummary}, {state.personalBestsSet} personal best{(state.personalBestsSet != 1 ? "s" : "")}, " +
                   $"and a season score of {state.seasonScore}. {rankText}. " +
                   $"{nextPhaseHint}";

        return new NarrativeMoment
        {
            type = "season_finale",
            headline = $"SEASON {state.season} COMPLETE",
            body = body,
            ctaLabel = "Begin Season " + (state.season + 1),
            ctaZone = "travel",
            accentColor = RunCyraDesignSystem.PrestigeGold,
            priority = 7,
        };
    }

    /// Returns a narrative when the athlete transitions from junior to senior. Null if not applicable.
    public static NarrativeMoment GetJuniorToProNarrative(WorldGameState state)
    {
        if (state == null || !string.Equals(state.careerPhase, "senior", StringComparison.OrdinalIgnoreCase))
        {
            return null;
        }

        return new NarrativeMoment
        {
            type = "career_phase_transition",
            headline = "WELCOME TO THE SENIOR CIRCUIT",
            body = $"{state.athleteName} has crossed out of junior competition. " +
                   "The junior days built your base — now the races get faster, the fields stronger, " +
                   "and the margins tighter. Senior athletics is a different discipline. " +
                   "You belong here. Prove it.",
            ctaLabel = "View New Meets",
            ctaZone = "travel",
            accentColor = RunCyraDesignSystem.MeetTierNational,
            priority = 9,
        };
    }

    /// Returns a zone upgrade narrative for a facility level increase.
    public static NarrativeMoment GetZoneUpgradeNarrative(WorldGameState state, string zone, int newLevel)
    {
        if (state == null)
        {
            return BuildFallback("UPGRADE COMPLETE", $"{zone} upgraded.", zone);
        }

        var (headline, body) = BuildZoneUpgradeCopy(zone, newLevel);

        return new NarrativeMoment
        {
            type = "zone_upgrade",
            headline = headline,
            body = body,
            ctaLabel = "Explore " + FormatZoneName(zone),
            ctaZone = zone,
            accentColor = RunCyraDesignSystem.BroadcastPrimary,
            priority = 5,
        };
    }

    /// Returns a daily challenge narrative from the current challenge state.
    public static NarrativeMoment GetDailyChallengeNarrative(WorldGameState state)
    {
        if (state == null)
        {
            return BuildFallback("DAILY CHALLENGE", "A challenge is waiting.", "stadium");
        }

        var status = state.dailyChallengeCompleted ? "COMPLETE" : "ACTIVE";
        var verb   = state.dailyChallengeCompleted ? "You nailed" : "Target:";
        var streakText = state.challengeStreak > 1
            ? $" Challenge streak: {state.challengeStreak} days."
            : string.Empty;

        // Field events express the target in metres; middle distance as m:ss; sprint as seconds.
        string chalEvN = (state.dailyChallengeEvent ?? string.Empty).ToUpperInvariant();
        bool chalIsField  = chalEvN == "LJ" || chalEvN == "LONG JUMP" ||
                            chalEvN == "TJ" || chalEvN == "TRIPLE JUMP";
        bool chalIsMid    = !chalIsField && (chalEvN == "800M" || chalEvN == "1500M" || state.dailyChallengeTarget >= 60f);
        string targetStr  = chalIsField
            ? $"{state.dailyChallengeTarget:0.00}m"
            : FormatTrackTime(state.dailyChallengeTarget, chalIsMid);

        return new NarrativeMoment
        {
            type = "daily_challenge",
            headline = $"DAILY CHALLENGE — {state.dailyChallengeEvent.ToUpper()} — {status}",
            body = $"{verb} {targetStr} in the {state.dailyChallengeEvent}.{streakText} " +
                   (state.dailyChallengeCompleted
                       ? "Bonus coins, fans, and season score have been credited."
                       : "Complete the challenge to unlock bonus rewards this week."),
            ctaLabel = state.dailyChallengeCompleted ? "Race Again" : "Race Now",
            ctaZone  = "stadium",
            accentColor = state.dailyChallengeCompleted ? RunCyraDesignSystem.PrestigeGold : RunCyraDesignSystem.UrgencyLow,
            priority = state.dailyChallengeCompleted ? 3 : 6,
        };
    }

    /// <summary>
    /// Returns a legendary narrative moment when the player breaks a field event world record.
    /// Call from <c>ApplyRaceProgression</c> when <c>isWR == true</c> for LJ/TJ.
    /// </summary>
    public static NarrativeMoment GetFieldWorldRecordNarrative(WorldGameState state,
        string eventName, float distance)
    {
        if (state == null)
            return BuildFallback("WORLD RECORD", "A new field world record!", "museum");

        string evN      = (eventName ?? string.Empty).ToUpperInvariant();
        bool   isTJ     = evN == "TJ" || evN == "TRIPLE JUMP";
        bool   isFemale = string.Equals(state.runnerGender, "female", System.StringComparison.OrdinalIgnoreCase);
        // Gender-correct WR reference — women break women's records, not men's.
        string wrRef = isTJ
            ? (isFemale ? "Inessa Kravets' 15.67 m" : "Jonathan Edwards' 18.29 m")
            : (isFemale ? "Galina Chistyakova's 7.52 m" : "Mike Powell's 8.95 m");
        string discN  = isTJ ? "Triple Jump" : "Long Jump";

        return new NarrativeMoment
        {
            type        = "field_world_record",
            headline    = $"WORLD RECORD — {discN.ToUpper()} — {distance:0.00}m",
            body        = $"{state.athleteName} has rewritten the record books. " +
                          $"{distance:0.00} metres in the {discN} — beyond {wrRef}. " +
                          $"Season {state.season}, Week {state.seasonWeek}. " +
                          "The world is watching.",
            ctaLabel    = "See Legacy",
            ctaZone     = "museum",
            accentColor = RunCyraDesignSystem.PrestigeGold,
            priority    = 10,
        };
    }

    /// Returns the highest-priority narrative moment based on current state and last race result.
    /// Priority ladder (highest wins):
    ///   10 — injury / world qualification / field world record
    ///    9 — comeback + upset win + world-title win
    ///    8 — personal best / injury caution
    ///    7 — podium (non-win) / fan milestone / season finale / career phase transition
    ///    5 — season midpoint / daily challenge / zone upgrades
    public static NarrativeMoment GetCurrentPriorityMoment(WorldGameState state, RaceProgressionResult lastRace)
    {
        if (state == null)
        {
            return BuildFallback("READY TO RACE", "Step onto the track.", "stadium");
        }

        // 1. Injury — always the loudest warning
        var injuryMoment = GetInjuryRiskNarrative(state);
        if (injuryMoment != null)
        {
            return injuryMoment;
        }

        // 2. World qualification milestone (priority 10)
        var qualMoment = GetWorldQualificationNarrative(state);
        if (qualMoment != null)
        {
            return qualMoment;
        }

        // 2b. World record — field events get a dedicated narrative; track events too.
        if (lastRace != null && lastRace.IsWorldRecord)
        {
            string focEvN = (state.focusEvent ?? string.Empty).ToUpperInvariant();
            bool isField  = focEvN == "LJ" || focEvN == "LONG JUMP" ||
                            focEvN == "TJ" || focEvN == "TRIPLE JUMP";
            if (isField)
                return GetFieldWorldRecordNarrative(state, state.focusEvent, lastRace.FinishTime);
            else
                return GetTrackWorldRecordNarrative(state, state.focusEvent, lastRace.FinishTime);
        }

        // 3. Career phase transition (junior → senior → pro → elite)
        var phaseMoment = GetJuniorToProNarrative(state);
        if (phaseMoment != null)
        {
            return phaseMoment;
        }

        // 4. Last-race results (comeback, upset, PB, podium)
        if (lastRace != null)
        {
            // Comeback wins are the rarest and most celebrated — highest sub-priority
            var comebackMoment = GetComebackNarrative(state, lastRace.FinishTime, lastRace.Place);
            if (comebackMoment != null)
            {
                return comebackMoment;
            }

            // Upset — ranked outsider beats the field
            var upsetMoment = GetUpsetWinNarrative(state, lastRace.Place, lastRace.FinishTime);
            if (upsetMoment != null)
            {
                return upsetMoment;
            }

            // Personal best — use FinishTime directly (PreviousBest = 0 if no prior mark)
            if (lastRace.IsPersonalBest)
            {
                return GetPersonalBestNarrative(
                    state,
                    state.focusEvent,
                    lastRace.FinishTime,
                    lastRace.PreviousBest);
            }

            // Podium finish (no PB, but still a noteworthy result)
            if (lastRace.Place <= 3)
            {
                var currentMeet = GameDataProvider.FindMeet(state.activeMeetId);
                var meetTier = currentMeet?.tier ?? "local";
                return GetPodiumNarrative(state, lastRace.Place, meetTier);
            }
        }

        // 5. Fan milestone (triggers exactly once at each fan count threshold)
        var fanMoment = GetFanMilestoneNarrative(state);
        if (fanMoment != null)
        {
            return fanMoment;
        }

        // 6. Season narrative arcs
        if (state.seasonWeek >= 12)
        {
            return GetSeasonFinaleNarrative(state);
        }
        if (state.seasonWeek is 6 or 7)
        {
            return GetSeasonMidpointNarrative(state);
        }
        if (state.seasonWeek <= 1)
        {
            return GetSeasonIntroNarrative(state);
        }

        // 7. Daily challenge (always available as a floor)
        return GetDailyChallengeNarrative(state);
    }

    /// Returns a one-line description of the given season week.
    public static string GetCalendarWeekSummary(WorldGameState state, int week)
    {
        if (state == null)
        {
            return $"Week {week}";
        }

        if (state.seasonCalendar != null)
        {
            for (var i = 0; i < state.seasonCalendar.Count; i++)
            {
                var entry = state.seasonCalendar[i];
                if (entry.week != week)
                {
                    continue;
                }

                return entry.round switch
                {
                    "travel" => $"Week {week} — Travel",
                    "heat" => $"Week {week} — Heat",
                    "semifinal" => $"Week {week} — Semifinal",
                    "final" => $"Week {week} — Final",
                    _ => ResolveWeekLabel(entry.meetId, week),
                };
            }
        }

        // Fallback based on week number
        return week switch
        {
            1 => $"Week 1 — Local Opener",
            2 or 3 => $"Week {week} — Training Week",
            4 or 5 => $"Week {week} — Local Series",
            6 or 7 => $"Week {week} — National Qualifier",
            8 or 9 => $"Week {week} — National Championship",
            10 or 11 => $"Week {week} — Continental Circuit",
            12 => $"Week 12 — Season Finale",
            _ => $"Week {week} — Training Week",
        };
    }

    /// Maps internal career phase id to display name.
    public static string GetPhaseDisplayName(string careerPhase)
    {
        return careerPhase switch
        {
            "junior" => "Junior Athlete",
            "senior" => "Senior Athlete",
            "pro" => "Professional",
            "elite" => "Elite",
            _ => "Athlete",
        };
    }

    // ── PRIVATE HELPERS ───────────────────────────────────────────────────────

    private static NarrativeMoment BuildFallback(string headline, string body, string zone)
    {
        return new NarrativeMoment
        {
            type = "generic",
            headline = headline,
            body = body,
            ctaLabel = "Continue",
            ctaZone = zone,
            accentColor = RunCyraDesignSystem.BroadcastDim,
            priority = 1,
        };
    }

    private static string BuildWinBody(WorldGameState state, string meetTier)
    {
        return meetTier?.ToLowerInvariant() switch
        {
            "diamond" => $"Diamond League champion. {state.athleteName} conquers the world's most prestigious circuit. " +
                         $"Season {state.season} is sealed in history.",
            "world" => $"World champion. {state.athleteName} wins at the highest level. " +
                       $"Season {state.season} has its defining moment. The gold is official.",
            "continental" => $"Continental champion. {state.athleteName} tops the podium at {meetTier} level. " +
                             "Eyes are turning toward the world stage.",
            "national" => $"National champion. {state.athleteName} stands at the top of the domestic podium. " +
                          "This win counts — selection panels are watching.",
            _ => $"{state.athleteName} wins the local event and claims first place. " +
                 "Every championship career started with a local win.",
        };
    }

    private static string BuildPodiumBody(WorldGameState state, int place, string meetTier)
    {
        var medalName = place == 2 ? "silver" : "bronze";
        return meetTier?.ToLowerInvariant() switch
        {
            "diamond" => $"A {medalName} medal at the Diamond League, {state.athleteName}. " +
                         "An elite podium in the world's premier athletics circuit.",
            "world" => $"A {medalName} medal at the World Championship, {state.athleteName}. " +
                       "The world's best were on this track — you finished among them.",
            "continental" => $"A {medalName} podium on the continental stage, {state.athleteName}. " +
                             "Strong result. The gap to gold is measurable.",
            "national" => $"{medalName.ToUpper()[0]}{medalName.Substring(1)} at nationals for {state.athleteName}. " +
                          "A national podium advances your ranking and sponsors notice.",
            _ => $"{state.athleteName} finishes {(place == 2 ? "second" : "third")} at the local meet. " +
                 "Podium experience builds race craft.",
        };
    }

    private static string BuildMedalSummary(WorldGameState state)
    {
        var parts = new List<string>();
        if (state.goldMedals > 0) parts.Add($"{state.goldMedals}G");
        if (state.silverMedals > 0) parts.Add($"{state.silverMedals}S");
        if (state.bronzeMedals > 0) parts.Add($"{state.bronzeMedals}B");
        return parts.Count > 0 ? string.Join(" / ", parts) : "no medals";
    }

    private static (string headline, string body) BuildZoneUpgradeCopy(string zone, int level)
    {
        return (zone, level) switch
        {
            ("lab", 2) => (
                "BIOMECHANICAL ANALYSIS ONLINE — STRIDE EFFICIENCY UNLOCKED",
                "The Lab has reached Level 2. Motion-capture analysis is now active — " +
                "stride efficiency insights will feed directly into your training plan."),
            ("lab", 3) => (
                "ADVANCED LAB SYSTEMS — LACTATE THRESHOLD PROFILING ACTIVE",
                "Level 3 Lab unlocked. Lactate threshold profiling and VO2 modelling are online. " +
                "Your training load targets are now data-driven."),
            ("lab", 4) => (
                "ELITE PERFORMANCE LAB — FULL DIAGNOSTICS SUITE",
                "The Lab is at world-class standard. Full diagnostic suite active — " +
                "every race feeds your performance model."),
            ("gym", 2) => (
                "GYM UPGRADE — STRENGTH PROGRAMME UNLOCKED",
                "Level 2 Gym. A structured strength programme is now available — " +
                "power output gains feed directly into acceleration."),
            ("gym", 3) => (
                "PERFORMANCE GYM — PLYOMETRIC SUITE ACTIVE",
                "Level 3 Gym. Plyometric and reactive strength work now available. " +
                "Explosive power improvements carry into the first 30 metres."),
            ("recovery", 2) => (
                "RECOVERY CENTRE — ICE BATH AND COMPRESSION SUITE",
                "Level 2 Recovery. Ice baths and compression therapy are operational. " +
                "Injury risk reduction per recovery session is now measurable."),
            ("recovery", 3) => (
                "ELITE RECOVERY — HYPERBARIC AND SOFT TISSUE SUITE",
                "Level 3 Recovery. Hyperbaric chamber and specialist soft tissue work online. " +
                "Return-to-train timelines shortened."),
            ("coach", 2) => (
                "COACH OFFICE UPGRADED — TACTICAL RACE PLANNING ACTIVE",
                "Level 2 Coach Office. Race split targets and tactical pacing plans are now part of every briefing."),
            ("coach", 3) => (
                "ELITE COACHING — INDIVIDUALISED PROGRAMME DESIGN",
                "Level 3 Coach Office. Fully individualised periodisation is active. " +
                "Peak performance can now be targeted at specific meets."),
            ("nutrition", 2) => (
                "NUTRITION CENTRE — RACE-DAY FUELLING PROTOCOLS",
                "Level 2 Nutrition. Race-day fuelling plans are operational — " +
                "energy management during competition is now optimised."),
            ("nutrition", 3) => (
                "ELITE NUTRITION — FULL PERIODISATION SUPPORT",
                "Level 3 Nutrition. Nutritional periodisation aligned to training load and competition calendar."),
            ("travel", 2) => (
                "TRAVEL OFFICE UPGRADED — CONTINENTAL CIRCUIT ACCESS",
                "Level 2 Travel Office. Continental meets are now bookable. " +
                "Scheduling priority for premium slots is active."),
            ("travel", 3) => (
                "ELITE TRAVEL — WORLD CIRCUIT ACCESS",
                "Level 3 Travel Office. World championship travel logistics are fully managed. " +
                "No more late arrivals to the biggest meets."),
            ("media", 2) => (
                "MEDIA CENTRE — SOCIAL PRESENCE ACTIVATED",
                "Level 2 Media. Structured social content is now in production — fan growth per race increases."),
            ("media", 3) => (
                "ELITE MEDIA — BROADCAST PARTNERSHIP SECURED",
                "Level 3 Media. Broadcast partnership active. Every major race generates national coverage."),
            _ => (
                $"{zone.ToUpper()} LEVEL {level} — UPGRADE COMPLETE",
                $"The {FormatZoneName(zone)} has been upgraded to Level {level}. " +
                "New capabilities are now available."),
        };
    }

    private static string FormatZoneName(string zone)
    {
        return zone switch
        {
            "lab" => "Lab",
            "gym" => "Gym",
            "recovery" => "Recovery",
            "coach" => "Coach Office",
            "nutrition" => "Nutrition Centre",
            "travel" => "Travel Office",
            "media" => "Media Centre",
            "shop" => "Shop",
            "museum" => "Museum",
            "stadium" => "Stadium",
            _ => zone,
        };
    }

    private static string ResolveWeekLabel(string meetId, int week)
    {
        return meetId switch
        {
            "local_opener" => $"Week {week} — Local Opener",
            "local_series" => $"Week {week} — Local Series",
            "national_qualifier" => $"Week {week} — National Qualifier",
            "national_championship" => $"Week {week} — National Championship",
            "continental_championship" => $"Week {week} — Continental Championship",
            "world_championship" => $"Week {week} — World Championship",
            _ => $"Week {week} — Training Week",
        };
    }

    /// <summary>
    /// Formats a track finish time as a narrative-friendly string.
    /// Sprint events (under 60 s): "10.23s".
    /// Middle-distance (800m, 1500m, ≥60 s): "1:44.82".
    /// </summary>
    private static string FormatTrackTime(float seconds, bool isMiddleDistance)
    {
        if (!isMiddleDistance || seconds < 60f) return $"{seconds:0.00}s";
        int mins = UnityEngine.Mathf.FloorToInt(seconds / 60f);
        float secs = seconds - mins * 60f;
        return $"{mins}:{secs:00.00}";
    }
}
