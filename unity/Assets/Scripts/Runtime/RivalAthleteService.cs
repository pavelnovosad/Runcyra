using System;
using System.Collections.Generic;
using UnityEngine;

/// <summary>
/// Rival athlete system with named rivals, personality traits, rivalry arcs,
/// head-to-head records, pre/post-race dialogue, and psychological pressure mechanics.
///
/// Rivals are persistent across sessions (stored in WorldGameState.inventory).
/// Each rival has:
///   – Personality (affects pacing strategy and psychological pressure)
///   – Rivalry heat score (increases with close finishes / trash talk)
///   – Head-to-head win/loss record vs the player
///   – Comeback momentum (rivals get fired up after the player beats them)
///   – Signature quote pool for pre-race and post-race dialogue
/// </summary>
public static class RivalAthleteService
{
    // ── Rival pool ──────────────────────────────────────────────────────────────
    public static readonly string[] RivalIds = { "rival_a", "rival_b", "rival_c", "rival_d", "rival_e" };

    public enum RivalPersonality
    {
        FastStarter,     // blazing first 30m, fades under pressure
        StrongFinisher,  // conserves, devastating final 50m
        MentalPressure,  // talks before race, tries to get in your head
        Consistent,      // machine-like even pace, unflappable
        Comeback,        // improves dramatically after losing to the player
    }

    // Display names seeded by tier and position — male athletes
    private static readonly string[][] TierNames =
    {
        // Local
        new[] { "Tom Hayward", "Jake Simms", "Leon Mwangi", "Darius Clark", "Petros Venn" },
        // Regional
        new[] { "Marcus Osei", "Finn Larsson", "Dante Vega", "Krish Arun", "Luca Ferri" },
        // National
        new[] { "Emeka Balogun", "Jens Brandt", "Ali Hassan", "Pierre Moreau", "Tomasz Wolski" },
        // Continental
        new[] { "Xavier Dupont", "Kwame Asante", "Nikos Papadis", "Ivan Sorokin", "Carlos Rocha" },
        // World
        new[] { "Dmitri Volkov", "Yusuf Adeyemi", "Layton Park", "Henrik Ström", "Bayo Mensah" },
        // Diamond
        new[] { "Obinna Ekwueme", "Sven Matthias", "Arsenio Cruz", "Fabien Lacroix", "Tao Kenji" },
    };

    // Display names for female athletes — used when player gender is "female"
    private static readonly string[][] TierNamesFemale =
    {
        // Local
        new[] { "Amy Hayward", "Kemi Osei", "Lena Voss", "Priya Sharma", "Silvia Renna" },
        // Regional
        new[] { "Jade Okafor", "Nia Williams", "Klara Novak", "Rosa Ferreira", "Yuki Tanaka" },
        // National
        new[] { "Chioma Eze", "Astrid Lindqvist", "Fatou Diallo", "Giulia Moretti", "Amara Diop" },
        // Continental
        new[] { "Solange Mendes", "Ifeoma Chukwu", "Vera Popova", "Laila Hassan", "Mei-Ying Liu" },
        // World
        new[] { "Kezia Adeyemi", "Miriam Volkov", "Abena Asante", "Elan Park", "Ingrid Ström" },
        // Diamond
        new[] { "Amara Ekwueme", "Elise Beaumont", "Ayana Bekele", "Fatima Cruz", "Hana Kenji" },
    };

    public enum RivalMindset { Confident, Aggressive, Intimidated }

    // Personality assigned per slot (deterministic, not random)
    private static readonly RivalPersonality[] SlotPersonalities =
    {
        RivalPersonality.FastStarter,
        RivalPersonality.StrongFinisher,
        RivalPersonality.MentalPressure,
        RivalPersonality.Consistent,
        RivalPersonality.Comeback,
    };

    /// <summary>
    /// Applies pre-race interaction mindset gesture (e.g. Focus, Intimidate, Respect) to rival.
    /// Modifies reaction latency and sprint aggressiveness.
    /// </summary>
    public static RivalMindset ApplyPreRaceMindset(string gestureType)
    {
        string g = gestureType?.ToLowerInvariant() ?? "";
        return g switch
        {
            "intimidate" => RivalMindset.Intimidated,
            "respect" => RivalMindset.Confident,
            _ => RivalMindset.Aggressive,
        };
    }

    // ── Pre-race quotes per personality ───────────────────────────────────────
    private static readonly Dictionary<RivalPersonality, string[]> PreRaceQuotes = new()
    {
        [RivalPersonality.FastStarter]    = new[] { "I'll be gone before you blink.", "First out of the blocks wins. Watch me.", "Don't bother looking for me — I'll be too far ahead." },
        [RivalPersonality.StrongFinisher] = new[] { "Stay close. The race starts at 60 metres.", "I'll let you lead. I enjoy running people down.", "The back straight is where champions are made." },
        [RivalPersonality.MentalPressure] = new[] { "You've been training hard. Too bad hard work isn't enough.", "Heard your PB dropped. Still miles behind mine.", "Enjoy the warm-up. The race itself will not be enjoyable for you." },
        [RivalPersonality.Consistent]     = new[] { "Every race, same result. Let's see if today's different.", "I run my race. You run yours. We both know how this ends.", "Consistency wins championships. Remember that." },
        [RivalPersonality.Comeback]       = new[] { "You got lucky last time.", "I've been preparing specifically for you.", "That loss changed me. You won't find the same athlete on the line today." },
    };

    // ── Post-race quotes (player wins) ────────────────────────────────────────
    private static readonly Dictionary<RivalPersonality, string[]> PostRaceWinQuotes = new()
    {
        [RivalPersonality.FastStarter]    = new[] { "You caught me at the end. Impressive endurance.", "I went out too hard. I'll fix that.", "Good race. I'll be back." },
        [RivalPersonality.StrongFinisher] = new[] { "How did you maintain that pace?! Respect.", "I couldn't close the gap. You ran perfectly.", "Today you were better. Not next time." },
        [RivalPersonality.MentalPressure] = new[] { "*silence*", "...I underestimated you.", "Fine. You earned that." },
        [RivalPersonality.Consistent]     = new[] { "Anomaly. I'll be consistent again next time.", "You peaked today. I'm steady every race.", "Noted. Adjusting strategy." },
        [RivalPersonality.Comeback]       = new[] { "You're pushing me to become something better. Thank you.", "Every time you beat me, I come back stronger.", "This isn't over." },
    };

    // ── Post-race quotes (rival wins) ─────────────────────────────────────────
    private static readonly Dictionary<RivalPersonality, string[]> PostRaceLossQuotes = new()
    {
        [RivalPersonality.FastStarter]    = new[] { "That's what pure speed looks like.", "No one catches me in the first 40.", "First. As expected." },
        [RivalPersonality.StrongFinisher] = new[] { "Did you feel that finish coming? I did.", "The last 50 metres — that's my territory.", "You held on well. Not well enough." },
        [RivalPersonality.MentalPressure] = new[] { "See? I told you.", "Talent beats hard work every time.", "Don't worry — maybe the next race." },
        [RivalPersonality.Consistent]     = new[] { "Like clockwork. Nothing personal.", "Consistent excellence. Every time.", "You'll need more than that to beat me." },
        [RivalPersonality.Comeback]       = new[] { "I studied every frame of that last race you beat me.", "Preparation is everything. I prepared for you.", "Next time it'll be even wider." },
    };

    // ── Middle-distance pre-race quotes (800m/1500m) ─────────────────────────
    private static readonly Dictionary<RivalPersonality, string[]> MiddleDistancePreRaceQuotes = new()
    {
        [RivalPersonality.FastStarter]    = new[] { "I'll put 30 metres on you through the bell. Good luck closing that.", "Two laps. I own the first one.", "My 400m split will ruin your race plan." },
        [RivalPersonality.StrongFinisher] = new[] { "Stay close. My last 200 will end this.", "The bell lap separates the athletes from the dreamers.", "I hope you've been working on your finishing kick." },
        [RivalPersonality.MentalPressure] = new[] { "I ran 1:43 in training this week. Just thought you should know.", "Your 400m splits are inconsistent. That'll cost you.", "Racing is chess. You don't have the endgame." },
        [RivalPersonality.Consistent]     = new[] { "I run the same race every time. That's why I win.", "Even pace, every lap. You haven't figured that out yet.", "I don't need a kick. I don't let you stay close enough to kick." },
        [RivalPersonality.Comeback]       = new[] { "I've restructured my entire race model since you beat me.", "You exposed a weakness last time. I fixed it.", "My aerobic threshold is something else now." },
    };

    // ── Middle-distance post-race quotes (player wins) ────────────────────────
    private static readonly Dictionary<RivalPersonality, string[]> MiddleDistancePostRaceWinQuotes = new()
    {
        [RivalPersonality.FastStarter]    = new[] { "You closed well. My front-running left you too much in reserve.", "That last 200 was something. Respect.", "Your aerobic base is stronger than I expected." },
        [RivalPersonality.StrongFinisher] = new[] { "You took the lead before my kick was ready. Well timed.", "I should have stayed closer through the middle.", "Your pacing was flawless. Nothing I could do." },
        [RivalPersonality.MentalPressure] = new[] { "*nods silently*", "You ran smart. I'll admit that.", "Solid race. Your pacing was better than mine." },
        [RivalPersonality.Consistent]     = new[] { "You were more consistent than me today. That doesn't happen often.", "Your splits were better. I have to acknowledge that.", "Unusual race for me. You forced it." },
        [RivalPersonality.Comeback]       = new[] { "You're still faster. I'm still improving.", "Good race. I'll use this.", "I'll see you at the next one." },
    };

    // ── Middle-distance post-race quotes (rival wins) ─────────────────────────
    private static readonly Dictionary<RivalPersonality, string[]> MiddleDistancePostRaceLossQuotes = new()
    {
        [RivalPersonality.FastStarter]    = new[] { "Two laps and gone. That's the plan, that's the result.", "I bet you didn't see me again after 300m.", "Front-running wins when you trust your fitness." },
        [RivalPersonality.StrongFinisher] = new[] { "The bell lap is my race. You just run a different event.", "Did you feel me coming with 150 to go? I saw your shoulders drop.", "That's what a real finishing kick looks like." },
        [RivalPersonality.MentalPressure] = new[] { "Exactly as I analysed. Your weakness is the back straight.", "The numbers don't lie. My aerobic threshold is higher.", "You ran well. Not well enough." },
        [RivalPersonality.Consistent]     = new[] { "Even splits, every lap. That's how it's done.", "I gave nothing away. You couldn't match my pace.", "Consistent excellence. Simple." },
        [RivalPersonality.Comeback]       = new[] { "I studied your race model and built the answer to it.", "The work I did after losing to you — you felt it today.", "Don't underestimate me again." },
    };

    // ── Field event pre-jump quotes ───────────────────────────────────────────
    private static readonly Dictionary<RivalPersonality, string[]> FieldPreJumpQuotes = new()
    {
        [RivalPersonality.FastStarter]    = new[] { "Full speed, full aggression — I'll be at the board before you can blink.", "Watch my approach. That's what maximal velocity looks like.", "I built my PB on this runway. Today's no different." },
        [RivalPersonality.StrongFinisher] = new[] { "The board is where it matters. I hit it clean every single time.", "My technique in flight is what separates me. Enjoy the view.", "Distance is won in the last phase. I know exactly what I'm doing." },
        [RivalPersonality.MentalPressure] = new[] { "Your board accuracy is inconsistent. Mine is surgical.", "Heard you've been struggling with fouls. Rough.", "Every metre I jump is another metre between us." },
        [RivalPersonality.Consistent]     = new[] { "I put in a mark every attempt. Let's see if you can do the same.", "Six attempts, six results. I don't waste jumps.", "Reliability is a competitive advantage. I have it." },
        [RivalPersonality.Comeback]       = new[] { "I've been working on a phase that will surprise you.", "That loss pushed me back to the lab. I've changed my technique.", "You won't jump farther than me today." },
    };

    // ── Field event post-jump quotes (player wins) ────────────────────────────
    private static readonly Dictionary<RivalPersonality, string[]> FieldPostJumpWinQuotes = new()
    {
        [RivalPersonality.FastStarter]    = new[] { "That approach speed — where did that come from?", "You hit the board perfectly. Impressive.", "Good jump. You deserved that." },
        [RivalPersonality.StrongFinisher] = new[] { "Your flight phase was something else today. Respect.", "I couldn't match that landing technique. Well done.", "Today you jumped better than me. That's all I'll say." },
        [RivalPersonality.MentalPressure] = new[] { "...Fine.", "That jump was a fluke. A big fluke.", "Enjoy it. My next attempt will undo it." },
        [RivalPersonality.Consistent]     = new[] { "You put together a clean session. I'll give you that.", "Anomaly. I'll be consistent next time.", "Good mark. I'll be more consistent." },
        [RivalPersonality.Comeback]       = new[] { "Every time you beat me, I learn something new.", "You're pushing me further. I'll be better for it.", "This rivalry is making both of us better. Watch what I do next season." },
    };

    // ── Field event post-jump quotes (rival wins) ─────────────────────────────
    private static readonly Dictionary<RivalPersonality, string[]> FieldPostJumpLossQuotes = new()
    {
        [RivalPersonality.FastStarter]    = new[] { "Speed into the board. Simple. Effective.", "That's the mark. Consistent approach speed wins.", "Runway speed translates to pit distance. Watch and learn." },
        [RivalPersonality.StrongFinisher] = new[] { "Did you see my flight phase? Held it perfectly.", "The landing made that jump. Drive those heels forward.", "I went farther in the pit. That's what preparation looks like." },
        [RivalPersonality.MentalPressure] = new[] { "Told you.", "Metres don't lie. Neither do I.", "Your foul rate is going to cost you a podium." },
        [RivalPersonality.Consistent]     = new[] { "Six attempts. Six marks. That's how it's done.", "No fouls, no drama, no problem.", "Consistent excellence. Every session." },
        [RivalPersonality.Comeback]       = new[] { "I rewatched every jump from our last session. This is the result.", "Preparation beats talent. I prepared specifically for this.", "Distance. In the record books tonight." },
    };

    // ── Extended profile ───────────────────────────────────────────────────────
    public struct RivalProfile
    {
        public string           id;
        public string           displayName;
        public int              rank;
        public float            personalBest;
        public int              wins;
        public int              tierIndex;
        public string           tier;
        public RivalPersonality personality;
        public float            rivalryHeat;    // 0-1: narrative intensity of the rivalry
        public int              h2hWins;        // player wins vs this rival
        public int              h2hLosses;      // player losses vs this rival
        public float            comebackMomentum; // spikes after player beats them
        public string           nationCode;     // 2-letter ISO for flag display
    }

    // ── Initialise rivals ──────────────────────────────────────────────────────
    public static void InitialiseRivals(WorldGameState state, string tier, System.Random rng = null)
    {
        rng ??= new System.Random();
        int tierIdx = TierToIndex(tier);
        bool isFemaleRival = string.Equals(state?.runnerGender, "female", StringComparison.OrdinalIgnoreCase);
        var namePool = isFemaleRival ? TierNamesFemale : TierNames;
        string[] names = namePool[Mathf.Clamp(tierIdx, 0, namePool.Length - 1)];

        string eventName = state?.focusEvent ?? "100m";
        string gender    = state?.runnerGender ?? "male";
        float  wr        = RaceResultRulesServiceV2.GetEventWorldRecord(eventName, gender);
        if (float.IsInfinity(wr) || wr <= 0f || wr >= float.MaxValue - 1f) wr = 9.58f;

        float[] tierWrMult = { 1.12f, 1.09f, 1.06f, 1.04f, 1.02f, 1.005f };
        float[] pbSpread   = { 0.30f, 0.25f, 0.20f, 0.15f, 0.10f, 0.08f  };
        // Field events: higher = better so divide rather than multiply to get below-WR basePB
        string evN = eventName.ToUpperInvariant();
        bool isFieldEvInit = evN == "LJ" || evN == "LONG JUMP" || evN == "TJ" || evN == "TRIPLE JUMP";
        float basePB = isFieldEvInit ? wr / tierWrMult[tierIdx] : wr * tierWrMult[tierIdx];
        float spread = pbSpread[tierIdx];

        string[] nationCodes = { "US", "KE", "DE", "FR", "JP", "BR", "GB", "JM", "NG", "ET" };

        for (int i = 0; i < RivalIds.Length; i++)
        {
            string rid = RivalIds[i];
            if (GetInt(state, $"{rid}_pbMs") > 0) continue;

            float pb   = basePB + (float)(rng.NextDouble() - 0.5) * spread * 2;
            // Track: rival's PB must be ABOVE the WR time (lower time = better → clamp to ≥ WR*1.002)
            // Field: rival's PB must be BELOW the WR distance (higher distance = better → clamp to ≤ WR*0.998)
            pb = isFieldEvInit ? Mathf.Min(pb, wr * 0.998f) : Mathf.Max(pb, wr * 1.002f);
            int   rank = Mathf.RoundToInt(Mathf.Lerp(10f, 200f, (float)i / (RivalIds.Length - 1)));
            int   wins = rng.Next(0, 5 + tierIdx * 3);

            SetInt(state, $"{rid}_pbMs",        Mathf.RoundToInt(pb * 1000));
            SetInt(state, $"{rid}_rank",         rank);
            SetInt(state, $"{rid}_wins",         wins);
            SetInt(state, $"{rid}_tier",         tierIdx);
            SetInt(state, $"{rid}_nameIdx",      i);
            SetInt(state, $"{rid}_personality",  i);  // maps to SlotPersonalities[i]
            SetInt(state, $"{rid}_rivalryHeat",  0);
            SetInt(state, $"{rid}_h2hWins",      0);
            SetInt(state, $"{rid}_h2hLosses",    0);
            SetInt(state, $"{rid}_comeback",     0);
            SetInt(state, $"{rid}_nationIdx",    rng.Next(nationCodes.Length));
        }
    }

    // ── Get all rivals ─────────────────────────────────────────────────────────
    public static List<RivalProfile> GetRivals(WorldGameState state)
    {
        int tierIdx = TierToIndex(SeasonProgressionService.GetCurrentTier(state));
        var list    = new List<RivalProfile>();
        string[] nationCodes = { "US", "KE", "DE", "FR", "JP", "BR", "GB", "JM", "NG", "ET" };

        foreach (var rid in RivalIds)
        {
            int pbMs = GetInt(state, $"{rid}_pbMs");
            if (pbMs <= 0) continue;

            int nameIdx    = GetInt(state, $"{rid}_nameIdx");
            int rt         = GetInt(state, $"{rid}_tier");
            int pIdx       = GetInt(state, $"{rid}_personality");
            int nationIdx  = GetInt(state, $"{rid}_nationIdx");
            bool isFemaleGet = string.Equals(state?.runnerGender, "female", StringComparison.OrdinalIgnoreCase);
            var tnamePool  = isFemaleGet ? TierNamesFemale : TierNames;
            string[] tnames= tnamePool[Mathf.Clamp(rt, 0, tnamePool.Length - 1)];

            list.Add(new RivalProfile
            {
                id               = rid,
                displayName      = tnames[Mathf.Clamp(nameIdx, 0, tnames.Length - 1)],
                rank             = GetInt(state, $"{rid}_rank"),
                personalBest     = pbMs / 1000f,
                wins             = GetInt(state, $"{rid}_wins"),
                tierIndex        = rt,
                tier             = IndexToTier(rt),
                personality      = SlotPersonalities[Mathf.Clamp(pIdx, 0, SlotPersonalities.Length - 1)],
                rivalryHeat      = GetInt(state, $"{rid}_rivalryHeat") / 1000f,
                h2hWins          = GetInt(state, $"{rid}_h2hWins"),
                h2hLosses        = GetInt(state, $"{rid}_h2hLosses"),
                comebackMomentum = GetInt(state, $"{rid}_comeback") / 1000f,
                nationCode       = nationCodes[Mathf.Clamp(nationIdx, 0, nationCodes.Length - 1)],
            });
        }

        return list;
    }

    // ── Record a race result between player and rival ─────────────────────────
    /// <summary>
    /// Call after each race involving a rival. Updates h2h record, rivalry heat,
    /// comeback momentum, and win counts.
    /// </summary>
    public static void RecordRaceResult(WorldGameState state, string rivalId,
        bool playerWon, float marginSeconds)
    {
        if (playerWon)
        {
            SetInt(state, $"{rivalId}_h2hWins",   GetInt(state, $"{rivalId}_h2hWins") + 1);
            // Rival gains comeback momentum — they train harder after each loss
            int comebackRaw = Mathf.Min(1000, GetInt(state, $"{rivalId}_comeback") + Mathf.RoundToInt(300f + marginSeconds * 50f));
            SetInt(state, $"{rivalId}_comeback", comebackRaw);
        }
        else
        {
            SetInt(state, $"{rivalId}_h2hLosses", GetInt(state, $"{rivalId}_h2hLosses") + 1);
            SetInt(state, $"{rivalId}_wins",       GetInt(state, $"{rivalId}_wins") + 1);
            // Rival's comeback momentum resets after a win
            SetInt(state, $"{rivalId}_comeback",  0);
        }

        // Rivalry heat spikes when margins are tight
        int heatDelta = marginSeconds < 0.05f ? 200
                      : marginSeconds < 0.15f ? 120
                      : marginSeconds < 0.50f ? 60
                      : 20;
        int heat = Mathf.Min(1000, GetInt(state, $"{rivalId}_rivalryHeat") + heatDelta);
        SetInt(state, $"{rivalId}_rivalryHeat", heat);
    }

    // ── Narrative dialogue ─────────────────────────────────────────────────────
    public static string GetPreRaceQuote(WorldGameState state, string rivalId, System.Random rng = null)
    {
        rng ??= new System.Random();
        int pIdx = GetInt(state, $"{rivalId}_personality");
        var pers  = SlotPersonalities[Mathf.Clamp(pIdx, 0, SlotPersonalities.Length - 1)];

        // High comeback momentum triggers a special line
        int comeback = GetInt(state, $"{rivalId}_comeback");
        if (comeback > 700 && rng.NextDouble() < 0.65)
            return PostRaceLossQuotes[RivalPersonality.Comeback][rng.Next(PostRaceLossQuotes[RivalPersonality.Comeback].Length)];

        // Select quote pool based on discipline: field, middle-distance, or sprint/hurdle.
        string focEvN  = (state?.focusEvent ?? string.Empty).ToUpperInvariant();
        bool isFieldQ  = focEvN == "LJ" || focEvN == "LONG JUMP" || focEvN == "TJ" || focEvN == "TRIPLE JUMP";
        bool isMiddleQ = !isFieldQ && (focEvN == "800M" || focEvN == "1500M");
        var quotes = isFieldQ  ? FieldPreJumpQuotes[pers]
                   : isMiddleQ ? MiddleDistancePreRaceQuotes[pers]
                   :              PreRaceQuotes[pers];
        return quotes[rng.Next(quotes.Length)];
    }

    public static string GetPostRaceQuote(WorldGameState state, string rivalId,
        bool playerWon, System.Random rng = null)
    {
        rng ??= new System.Random();
        int pIdx  = GetInt(state, $"{rivalId}_personality");
        var pers   = SlotPersonalities[Mathf.Clamp(pIdx, 0, SlotPersonalities.Length - 1)];
        // Select quote pool based on discipline: field, middle-distance, or sprint/hurdle.
        string focEvNPost = (state?.focusEvent ?? string.Empty).ToUpperInvariant();
        bool isFieldPost  = focEvNPost == "LJ" || focEvNPost == "LONG JUMP" ||
                            focEvNPost == "TJ" || focEvNPost == "TRIPLE JUMP";
        bool isMiddlePost = !isFieldPost && (focEvNPost == "800M" || focEvNPost == "1500M");
        Dictionary<RivalPersonality, string[]> winPool  = isFieldPost  ? FieldPostJumpWinQuotes
                                                        : isMiddlePost ? MiddleDistancePostRaceWinQuotes
                                                        :                PostRaceWinQuotes;
        Dictionary<RivalPersonality, string[]> lossPool = isFieldPost  ? FieldPostJumpLossQuotes
                                                        : isMiddlePost ? MiddleDistancePostRaceLossQuotes
                                                        :                PostRaceLossQuotes;
        var quotes = playerWon ? winPool[pers] : lossPool[pers];
        return quotes[rng.Next(quotes.Length)];
    }

    // ── Head-to-head summary string ───────────────────────────────────────────
    public static string GetH2HRecord(WorldGameState state, string rivalId)
    {
        int wins   = GetInt(state, $"{rivalId}_h2hWins");
        int losses = GetInt(state, $"{rivalId}_h2hLosses");
        return $"{wins}W – {losses}L";
    }

    // ── Rivalry heat label ─────────────────────────────────────────────────────
    public static string GetRivalryHeatLabel(float heat01) => heat01 switch
    {
        >= 0.80f => "FIERCE RIVALRY",
        >= 0.55f => "Intense",
        >= 0.30f => "Growing",
        _        => "Acquaintances",
    };

    // ── Pacing modifier from personality + comeback momentum ──────────────────
    /// <summary>
    /// Returns a phase-dependent speed multiplier for AI simulation.
    /// early = 0-35m, mid = 35-80m, late = 80m-finish.
    /// </summary>
    public static (float early, float mid, float late) GetPacingMultipliers(
        RivalPersonality personality, float comebackMomentum)
    {
        float cb = 1f + comebackMomentum * 0.04f;  // up to +4% when fully charged

        return personality switch
        {
            RivalPersonality.FastStarter    => (1.08f * cb, 0.98f, 0.90f),
            RivalPersonality.StrongFinisher => (0.95f,      1.00f, 1.10f * cb),
            RivalPersonality.MentalPressure => (1.02f * cb, 1.02f, 1.02f),
            RivalPersonality.Consistent     => (1.00f * cb, 1.00f, 1.00f),
            RivalPersonality.Comeback       => (1.00f,      1.02f, 1.06f * cb),
            _                              => (1.00f,      1.00f, 1.00f),
        };
    }

    // ── Offline progression ─────────────────────────────────────────────────────
    public static void SimulateOfflineProgress(WorldGameState state, double offlineHours, System.Random rng = null)
    {
        rng ??= new System.Random();
        float hours = (float)Mathf.Min((float)offlineHours, 72f);

        string eventName = state?.focusEvent ?? "100m";
        string gender    = state?.runnerGender ?? "male";
        float  wrVal     = RaceResultRulesServiceV2.GetEventWorldRecord(eventName, gender);
        if (float.IsInfinity(wrVal) || wrVal <= 0f || wrVal >= float.MaxValue - 1f) wrVal = 9.58f;

        // For track events pbMs is in milliseconds, lower = better (time).
        // For field events pbMs is in millimetres, higher = better (distance).
        string evNorm    = eventName.ToUpperInvariant();
        bool   isField   = evNorm == "LJ" || evNorm == "LONG JUMP" || evNorm == "TJ" || evNorm == "TRIPLE JUMP";
        // Track: rivals can't go BELOW WR time (99% of WR in ms)
        // Field: rivals can't go ABOVE WR distance (101% of WR in mm — giving a tiny buffer)
        int    wrLimitMs = Mathf.RoundToInt(wrVal * (isField ? 1010f : 990f));

        foreach (var rid in RivalIds)
        {
            int pbMs = GetInt(state, $"{rid}_pbMs");
            if (pbMs <= 0) continue;

            int blocks = Mathf.FloorToInt(hours / 8f);
            int pIdx   = GetInt(state, $"{rid}_personality");
            var pers   = SlotPersonalities[Mathf.Clamp(pIdx, 0, SlotPersonalities.Length - 1)];

            // Comeback rivals improve faster offline
            float improveMult = pers == RivalPersonality.Comeback ? 1.5f : 1.0f;

            for (int b = 0; b < blocks; b++)
            {
                if (rng.NextDouble() < 0.40f)
                {
                    int improvementMs = Mathf.RoundToInt(rng.Next(1, 6) * improveMult);
                    if (isField)
                        pbMs = Mathf.Min(pbMs + improvementMs, wrLimitMs);  // field: higher is better
                    else
                        pbMs = Mathf.Max(pbMs - improvementMs, wrLimitMs);  // track: lower is better
                    SetInt(state, $"{rid}_pbMs", pbMs);
                }
            }

            int rank = GetInt(state, $"{rid}_rank");
            rank += rng.Next(-3, 4);
            rank  = Mathf.Clamp(rank, 1, 9999);
            SetInt(state, $"{rid}_rank", rank);

            // Comeback momentum decays slowly offline (they were training, not racing)
            int comeback = GetInt(state, $"{rid}_comeback");
            comeback = Mathf.Max(0, comeback - Mathf.RoundToInt(blocks * 5f));
            SetInt(state, $"{rid}_comeback", comeback);
        }
    }

    // ── Season end advancement ─────────────────────────────────────────────────
    public static void AdvanceAtSeasonEnd(WorldGameState state, System.Random rng = null)
    {
        rng ??= new System.Random();
        string eventName = state?.focusEvent ?? "100m";
        string gender    = state?.runnerGender ?? "male";
        float  wrVal     = RaceResultRulesServiceV2.GetEventWorldRecord(eventName, gender);
        if (float.IsInfinity(wrVal) || wrVal <= 0f || wrVal >= float.MaxValue - 1f) wrVal = 9.58f;
        string evNorm    = eventName.ToUpperInvariant();
        bool   isField   = evNorm == "LJ" || evNorm == "LONG JUMP" || evNorm == "TJ" || evNorm == "TRIPLE JUMP";
        int    wrLimitMs = Mathf.RoundToInt(wrVal * (isField ? 1010f : 990f));

        foreach (var rid in RivalIds)
        {
            int pbMs = GetInt(state, $"{rid}_pbMs");
            if (pbMs <= 0) continue;

            int pIdx     = GetInt(state, $"{rid}_personality");
            var pers     = SlotPersonalities[Mathf.Clamp(pIdx, 0, SlotPersonalities.Length - 1)];
            int comeback = GetInt(state, $"{rid}_comeback");

            // Comeback rivals improve dramatically at season end if they have high momentum
            float bigImprovChance = pers == RivalPersonality.Comeback && comeback > 500 ? 0.65f : 0.30f;

            if (rng.NextDouble() < bigImprovChance)
            {
                int improvementMs = rng.Next(50, 200);
                if (pers == RivalPersonality.Comeback && comeback > 700) improvementMs += rng.Next(50, 100);
                if (isField)
                    pbMs = Mathf.Min(pbMs + improvementMs, wrLimitMs);  // field: higher is better
                else
                    pbMs = Mathf.Max(pbMs - improvementMs, wrLimitMs);  // track: lower is better
                SetInt(state, $"{rid}_pbMs", pbMs);
                int rank = Mathf.Max(1, GetInt(state, $"{rid}_rank") - rng.Next(5, 20));
                SetInt(state, $"{rid}_rank", rank);
                SetInt(state, $"{rid}_wins", GetInt(state, $"{rid}_wins") + rng.Next(1, 4));
            }

            // Rivalry heat decays 20% at season end (new season, fresh start)
            int heat = Mathf.RoundToInt(GetInt(state, $"{rid}_rivalryHeat") * 0.80f);
            SetInt(state, $"{rid}_rivalryHeat", heat);

            // Comeback momentum resets at season end
            SetInt(state, $"{rid}_comeback", 0);
        }
    }

    // ── Generate race opponents ────────────────────────────────────────────────
    public static List<(string name, float targetPB, int rank, RivalPersonality personality, float comebackMult)>
        GetRaceOpponents(WorldGameState state, int numSlots, string meetTier, System.Random rng = null)
    {
        rng ??= new System.Random();
        var rivals = GetRivals(state);
        var result = new List<(string, float, int, RivalPersonality, float)>();

        int rivalCount = Mathf.Min(rivals.Count, numSlots - 1);
        for (int i = 0; i < rivalCount; i++)
        {
            var r = rivals[i];
            result.Add((r.displayName, r.personalBest, r.rank, r.personality, r.comebackMomentum));
        }

        string eventName = state?.focusEvent ?? "100m";
        string gender    = state?.runnerGender ?? "male";
        float  wr        = RaceResultRulesServiceV2.GetEventWorldRecord(eventName, gender);
        if (float.IsInfinity(wr) || wr <= 0f || wr >= float.MaxValue - 1f) wr = 9.58f;

        float[] tierWrMult = { 1.12f, 1.09f, 1.06f, 1.04f, 1.02f, 1.005f };
        int tierIdx = TierToIndex(meetTier);
        // For track events: higher multiplier = slower time (further from WR).
        // For field events (Long Jump etc.): higher multiplier = shorter distance, so invert.
        string evNorm = eventName.ToUpperInvariant();
        bool isFieldEv = evNorm == "LJ" || evNorm == "LONG JUMP" || evNorm == "TJ" || evNorm == "TRIPLE JUMP";
        float basePB = isFieldEv
            ? wr / tierWrMult[tierIdx]    // field: divide so local rivals jump shorter than WR
            : wr * tierWrMult[tierIdx];   // track: multiply so local rivals run slower than WR

        string[] genericNames = { "A. Okafor", "T. Braun", "K. Yamada", "D. Nkrumah", "F. Reyes", "P. Novak", "J. Andersen" };
        while (result.Count < numSlots)
        {
            float pb   = basePB + (float)(rng.NextDouble() - 0.5) * 0.4f;
            int   rank = rng.Next(50, 500);
            string name= genericNames[rng.Next(genericNames.Length)];
            result.Add((name, pb, rank, RivalPersonality.Consistent, 0f));
        }

        for (int i = result.Count - 1; i > 0; i--)
        {
            int j = rng.Next(i + 1);
            (result[i], result[j]) = (result[j], result[i]);
        }

        return result;
    }

    // ── Rivalry arc summary for narrative UI ─────────────────────────────────
    public static string GetRivalryArcSummary(WorldGameState state, string rivalId)
    {
        int wins   = GetInt(state, $"{rivalId}_h2hWins");
        int losses = GetInt(state, $"{rivalId}_h2hLosses");
        int heat   = GetInt(state, $"{rivalId}_rivalryHeat");
        int pIdx   = GetInt(state, $"{rivalId}_personality");
        var pers   = SlotPersonalities[Mathf.Clamp(pIdx, 0, SlotPersonalities.Length - 1)];

        int total = wins + losses;
        if (total == 0) return "You haven't raced yet. This rivalry is unwritten.";

        string dominance = wins > losses * 2 ? "dominant" : wins > losses ? "ahead" : wins == losses ? "deadlocked" : "behind";
        string focEvRiv  = (state?.focusEvent ?? string.Empty).ToUpperInvariant();
        bool isMidRiv    = focEvRiv == "800M" || focEvRiv == "1500M";

        if (isMidRiv)
        {
            return pers switch
            {
                RivalPersonality.Comeback      => $"You're {dominance} ({wins}W-{losses}L). Every defeat reshapes their race model. Expect a different athlete each time.",
                RivalPersonality.MentalPressure => $"You're {dominance} ({wins}W-{losses}L). They dissect your splits. Your execution must be tighter than their analysis.",
                RivalPersonality.FastStarter   => $"You're {dominance} ({wins}W-{losses}L). Match their early pace without burning out — the bell lap is where this rivalry is decided.",
                RivalPersonality.StrongFinisher=> $"You're {dominance} ({wins}W-{losses}L). Build a lead before the final 200m — their closing kick is the most dangerous weapon in the field.",
                _                              => $"You're {dominance} in head-to-head ({wins}W-{losses}L). A tactical battle every time you share the track.",
            };
        }

        return pers switch
        {
            RivalPersonality.Comeback      => $"You're {dominance} in head-to-head ({wins}W-{losses}L). Every loss makes them stronger. Watch their next race.",
            RivalPersonality.MentalPressure => $"You're {dominance} ({wins}W-{losses}L). They talk, you run. Your record says more than their words.",
            RivalPersonality.FastStarter   => $"You're {dominance} ({wins}W-{losses}L). Hold your nerve in the first 30m — don't let the gap become a mental mountain.",
            RivalPersonality.StrongFinisher => $"You're {dominance} ({wins}W-{losses}L). If you're ahead at 60m, protect your lead through the finish.",
            _                              => $"You're {dominance} in head-to-head ({wins}W-{losses}L). A fierce and evenly matched rivalry.",
        };
    }

    // ── Helpers ───────────────────────────────────────────────────────────────
    private static int TierToIndex(string tier) => (tier ?? "local").ToLowerInvariant() switch
    {
        "local"       => 0, "regional"    => 1, "national"    => 2,
        "continental" => 3, "world"       => 4, "diamond"     => 5, _ => 0,
    };

    private static string IndexToTier(int idx) => idx switch
    {
        0 => "local", 1 => "regional", 2 => "national",
        3 => "continental", 4 => "world", 5 => "diamond", _ => "local",
    };

    private static int GetInt(WorldGameState state, string key)
    {
        foreach (var e in state.inventory)
            if (e.itemId == key) return e.quantity;
        return 0;
    }

    private static void SetInt(WorldGameState state, string key, int value)
    {
        foreach (var e in state.inventory)
        {
            if (e.itemId == key) { e.quantity = value; return; }
        }
        state.inventory.Add(new WorldInventoryEntry { itemId = key, quantity = value });
    }
}
