using System;
using System.Collections.Generic;
using UnityEngine;

/// Builds structured post-race debrief data for the finish panel.
/// Covers items 601-700 of the RunCyra upgrade plan.
public static class PostRaceDebriefService
{
    // ── DATA TYPES ────────────────────────────────────────────────────────────

    public class DebriefSection
    {
        public string label = string.Empty;
        public string value = string.Empty;
        public string context = string.Empty;
        public bool isHighlight;
        public Color accentColor = RunCyraDesignSystem.BroadcastPrimary;
    }

    public class RaceDebrief
    {
        public string headline = string.Empty;
        public string subHeadline = string.Empty;
        public string finishTimeDisplay = string.Empty;
        public string medalDisplay = string.Empty;
        public List<DebriefSection> sections = new List<DebriefSection>();
        public string coachTip = string.Empty;
        public string pbDeltaDisplay = string.Empty;
        public bool isPB;
        public bool isWin;
        public string windStatus = string.Empty;

        /// CTA button labels, parallel-indexed with ctaZones.
        public List<string> ctaLabels = new List<string>();

        /// CTA target zones, parallel-indexed with ctaLabels.
        public List<string> ctaZones = new List<string>();

        /// One of: local / national / world
        public string debriefTier = "local";
    }

    // ── PUBLIC API ────────────────────────────────────────────────────────────

    /// Assembles the full post-race debrief for the finish panel.
    public static RaceDebrief BuildDebrief(
        WorldGameState state,
        string eventName,
        float finishTime,
        float reactionTime,
        float peakSpeed,
        int bestCombo,
        float[] splitTimes,
        float[] splitFractions,
        float windMs,
        bool windLegal,
        RaceProgressionResult reward,
        string meetTier)
    {
        if (state == null)
        {
            return BuildFallbackDebrief(eventName, finishTime, meetTier);
        }

        var isPB = reward != null && reward.IsPersonalBest;
        var isWin = reward != null && reward.Place == 1;
        var place = reward?.Place ?? 1;
        var medal = reward?.Medal ?? string.Empty;
        var prevBest = reward?.PreviousBest ?? -1f;

        // ── Headline ──────────────────────────────────────────────────────────
        var headline = BuildHeadline(place, medal, isPB, eventName);
        var subHeadline = BuildSubHeadline(state, place, meetTier, isPB);

        // ── PB delta — field events use metres (higher=better), track uses seconds (lower=better) ──
        string evNormDebrief  = (eventName ?? string.Empty).ToUpperInvariant();
        bool isFieldDebrief   = evNormDebrief == "LJ" || evNormDebrief == "LONG JUMP" ||
                                evNormDebrief == "TJ" || evNormDebrief == "TRIPLE JUMP";
        bool isMiddleDebrief  = !isFieldDebrief && (evNormDebrief == "800M" || evNormDebrief == "1500M" || finishTime >= 60f);
        // Middle distance: FormatFinishTime already shows "1:47.34" — no extra unit suffix.
        // Sprint: "10.23s". Field: "8.05m".
        string resultUnit     = isFieldDebrief ? "m" : isMiddleDebrief ? "" : "s";

        var pbDelta = string.Empty;
        if (isPB && prevBest > 0f)
        {
            // Track: improvement = prevBest − finishTime (positive when faster).
            // Field: improvement = finishTime − prevBest (positive when longer).
            var delta = isFieldDebrief ? finishTime - prevBest : prevBest - finishTime;
            pbDelta = $"+{delta:0.000}{resultUnit}";
        }
        else if (isPB)
        {
            pbDelta = "First official mark";
        }

        // ── Wind status ───────────────────────────────────────────────────────
        var windStatusText = BuildWindStatus(windMs, windLegal);

        // ── Sections ──────────────────────────────────────────────────────────
        var sections = new List<DebriefSection>();

        // 1 — Finish time / distance
        var pbImprovStr = isPB && prevBest > 0f
            ? $"PB by {(isFieldDebrief ? finishTime - prevBest : prevBest - finishTime):0.000}{resultUnit}"
            : isPB ? "First official mark"
            : prevBest > 0f ? $"PB {FormatFinishTime(prevBest)}{resultUnit}" : string.Empty;
        sections.Add(new DebriefSection
        {
            label = isFieldDebrief ? "Distance" : "Finish Time",
            value = FormatFinishTime(finishTime) + resultUnit,
            context = pbImprovStr,
            isHighlight = isPB,
            accentColor = isPB ? RunCyraDesignSystem.BroadcastPrimary : RunCyraDesignSystem.PanelLight,
        });

        // 2 — Reaction time (track) / Approach quality (field events)
        if (isFieldDebrief)
        {
            // For LJ/TJ the reaction section becomes "Approach Quality".
            // We repurpose the reaction time value (approach run rhythm) with field-specific cues.
            string approachQuality = reactionTime <= 0.150f
                ? "Explosive start — maximal acceleration onto the board"
                : reactionTime <= 0.175f
                    ? "Good rhythm through approach"
                    : reactionTime <= 0.210f
                        ? "Slight hesitation in run-up — build to full speed earlier"
                        : "Slow approach — work on your acceleration phase";
            sections.Add(new DebriefSection
            {
                label = "Approach",
                value = $"{reactionTime:0.000}s",
                context = approachQuality,
                isHighlight = reactionTime <= 0.155f,
                accentColor = reactionTime <= 0.155f
                    ? new Color(0.22f, 0.98f, 0.38f, 1f)
                    : RunCyraDesignSystem.BroadcastDim,
            });
        }
        else
        {
            var reactionColor = GetReactionColor(reactionTime);
            var reactionContext = reactionTime < 0.100f
                ? "DQ range — false start risk"
                : reactionTime < 0.150f
                    ? "Elite start"
                    : reactionTime < 0.165f
                        ? "Clean start"
                        : reactionTime < 0.180f
                            ? "Slightly slow off blocks"
                            : "Late reaction — time lost here";
            sections.Add(new DebriefSection
            {
                label = "Reaction Time",
                value = $"{reactionTime:0.000}s",
                context = reactionContext,
                isHighlight = reactionTime >= 0.100f && reactionTime < 0.150f,
                accentColor = reactionColor,
            });
        }

        // 3 — Peak speed (approach run speed for field events)
        var peakKmh = peakSpeed * 3.6f;
        string peakSpeedCtx = isFieldDebrief
            ? $"{peakKmh:0.0} km/h  —  approach speed at board"
            : $"{peakKmh:0.0} km/h";
        float fieldSpeedTarget = isFieldDebrief ? 9.8f : 11.0f;  // LJ/TJ approach ~9-10 m/s
        sections.Add(new DebriefSection
        {
            label = isFieldDebrief ? "Approach Speed" : "Peak Speed",
            value = $"{peakSpeed:0.00} m/s",
            context = peakSpeedCtx,
            isHighlight = peakSpeed >= fieldSpeedTarget,
            accentColor = RunCyraDesignSystem.BroadcastSecondary,
        });

        // 4 — Best combo / Approach rhythm
        var rhythmLabel = GetRhythmLabel(bestCombo);
        sections.Add(new DebriefSection
        {
            label = isFieldDebrief ? "Approach Rhythm" : "Best Combo",
            value = $"x{bestCombo} COMBO",
            context = rhythmLabel + (isFieldDebrief ? " approach cadence" : " rhythm"),
            isHighlight = bestCombo >= 7,
            accentColor = bestCombo >= 7
                ? RunCyraDesignSystem.PrestigeGold
                : bestCombo >= 5
                    ? RunCyraDesignSystem.BroadcastPrimary
                    : RunCyraDesignSystem.UrgencyMid,
        });

        // 4b — Field events: session best distance from scoreboard service
        if (isFieldDebrief)
        {
            float sessionBestDist = FieldEventScoreboardService.GetPlayerBoard().bestMark;
            if (sessionBestDist > 0f)
            {
                bool isSBPB = isPB && sessionBestDist >= finishTime;
                sections.Add(new DebriefSection
                {
                    label = "Session Best",
                    value = $"{sessionBestDist:0.00}m",
                    context = isSBPB ? "Personal best — season record updated" : "Best legal mark this session",
                    isHighlight = isSBPB,
                    accentColor = isSBPB ? RunCyraDesignSystem.PrestigeGold : RunCyraDesignSystem.BroadcastPrimary,
                });
            }

            // Attempt breakdown: valid vs foul count
            int validJumps = FieldEventScoreboardService.GetPlayerBoard().bestAttempt > 0
                ? CountValidAttempts(FieldEventScoreboardService.GetPlayerBoard())
                : 0;
            sections.Add(new DebriefSection
            {
                label = "Attempts",
                value = $"{validJumps} / {FieldEventScoreboardService.MaxAttempts} valid",
                context = validJumps == FieldEventScoreboardService.MaxAttempts
                    ? "Clean — no fouls!"
                    : validJumps >= 4 ? "Good consistency"
                    : "Reduce fouls to maximise scoring attempts",
                isHighlight = validJumps == FieldEventScoreboardService.MaxAttempts,
                accentColor = validJumps == FieldEventScoreboardService.MaxAttempts
                    ? RunCyraDesignSystem.PrestigeGold
                    : RunCyraDesignSystem.BroadcastDim,
            });
        }

        // 5 — Split breakdown (25%, 50%, 75% if available)
        if (splitTimes != null && splitFractions != null)
        {
            var splitLabels = new[] { "25%", "50%", "75%" };
            for (var i = 0; i < Mathf.Min(3, Mathf.Min(splitTimes.Length, splitFractions.Length)); i++)
            {
                var splitPct = splitFractions[i] * 100f;
                // FormatSplitTime returns "m:ss.xx" for times >= 60s — don't append "s" in that case.
                float st = splitTimes[i];
                string stStr = FormatSplitTime(st) + (st >= 60f ? "" : "s");
                sections.Add(new DebriefSection
                {
                    label = $"Split {splitLabels[i]}",
                    value = stStr,
                    context = $"{splitPct:0.0}% of race distance",
                    isHighlight = false,
                    accentColor = RunCyraDesignSystem.BroadcastDim,
                });
            }
        }

        // 6 — Wind
        var windSign = windMs >= 0f ? "+" : string.Empty;
        sections.Add(new DebriefSection
        {
            label = "Wind",
            value = $"{windSign}{windMs:0.0} m/s",
            context = windLegal ? "Legal" : "Wind aided — not for record",
            isHighlight = !windLegal,
            accentColor = windLegal ? RunCyraDesignSystem.BroadcastDim : RunCyraDesignSystem.UrgencyMid,
        });

        // 7 — Weather
        if (!string.IsNullOrEmpty(state.currentWeather))
        {
            var weatherDisplay = FormatWeatherDisplay(state.currentWeather);
            sections.Add(new DebriefSection
            {
                label = "Conditions",
                value = weatherDisplay,
                context = WindConditionNote(windMs, state.currentWeather),
                isHighlight = false,
                accentColor = RunCyraDesignSystem.PanelLight,
            });
        }

        // 8 — Placement
        var placementContext = GetPlacementContext(place, meetTier);
        var medalColor = medal switch
        {
            "Gold" => RunCyraDesignSystem.PrestigeGold,
            "Silver" => RunCyraDesignSystem.PrestigeSilver,
            "Bronze" => RunCyraDesignSystem.PrestigeBronze,
            _ => RunCyraDesignSystem.PanelLight,
        };
        sections.Add(new DebriefSection
        {
            label = "Placement",
            value = $"P{place}" + (string.IsNullOrEmpty(medal) ? string.Empty : $" — {medal}"),
            context = placementContext,
            isHighlight = place <= 3,
            accentColor = medalColor,
        });

        // 9 — Season score delta
        if (reward != null && reward.SeasonScore > 0)
        {
            sections.Add(new DebriefSection
            {
                label = "Season Score",
                value = $"+{reward.SeasonScore}",
                context = $"Total: {state.seasonScore} pts",
                isHighlight = reward.ChallengeCompleted,
                accentColor = reward.ChallengeCompleted ? RunCyraDesignSystem.PrestigeGold : RunCyraDesignSystem.BroadcastDim,
            });
        }

        // 10 — Ranking movement
        if (state.worldRank < 9999)
        {
            sections.Add(new DebriefSection
            {
                label = "Rankings",
                value = $"World #{state.worldRank}",
                context = $"National #{state.nationalRank}",
                isHighlight = state.worldRank <= 24,
                accentColor = state.worldRank <= 24 ? RunCyraDesignSystem.MeetTierWorld : RunCyraDesignSystem.BroadcastDim,
            });
        }
        else if (state.nationalRank < 999)
        {
            sections.Add(new DebriefSection
            {
                label = "National Rank",
                value = $"#{state.nationalRank}",
                context = string.Empty,
                isHighlight = state.nationalRank <= 10,
                accentColor = RunCyraDesignSystem.BroadcastDim,
            });
        }

        // 11 — Sponsor clause status
        if (!string.IsNullOrEmpty(state.currentContractId))
        {
            var sponsorData = FindSponsorById(state.currentContractId);
            if (sponsorData != null)
            {
                var clauseMet = isPB; // Simple heuristic: PB = clause met (caller can override)
                sections.Add(new DebriefSection
                {
                    label = "Sponsor Clause",
                    value = clauseMet ? "MET" : "PENDING",
                    context = sponsorData.performanceClause,
                    isHighlight = clauseMet,
                    accentColor = clauseMet ? RunCyraDesignSystem.PrestigeGold : RunCyraDesignSystem.UrgencyLow,
                });
            }
        }

        // 12 — Daily challenge status
        if (!state.dailyChallengeCompleted)
        {
            var challengeMet = reward != null && reward.ChallengeCompleted;
            string challengeEvN = (state.dailyChallengeEvent ?? string.Empty).ToUpperInvariant();
            bool challengeIsField  = challengeEvN == "LJ" || challengeEvN == "LONG JUMP" ||
                                    challengeEvN == "TJ" || challengeEvN == "TRIPLE JUMP";
            bool challengeIsMid    = !challengeIsField && state.dailyChallengeTarget >= 60f;
            string challengeTargetStr;
            if (challengeIsField)
                challengeTargetStr = $"{state.dailyChallengeTarget:0.00}m";
            else if (challengeIsMid)
            {
                int cm = UnityEngine.Mathf.FloorToInt(state.dailyChallengeTarget / 60f);
                float cs = state.dailyChallengeTarget - cm * 60f;
                challengeTargetStr = $"{cm}:{cs:00.00}";
            }
            else
                challengeTargetStr = $"{state.dailyChallengeTarget:0.00}s";
            sections.Add(new DebriefSection
            {
                label = "Daily Challenge",
                value = challengeMet ? "COMPLETE" : "INCOMPLETE",
                context = $"{state.dailyChallengeEvent} — target {challengeTargetStr}",
                isHighlight = challengeMet,
                accentColor = challengeMet ? RunCyraDesignSystem.PrestigeGold : RunCyraDesignSystem.UrgencyLow,
            });
        }

        // 13 — Rival moment (if a rival was in the race)
        var rivals = RivalAthleteService.GetRivals(state);
        if (rivals.Count > 0 && reward != null)
        {
            var primaryRival = rivals[0];
            bool playerBeatRival = place < 3; // simplified: assume rivals placed around 3rd+
            string rivalReaction = RivalAthleteService.GetPostRaceQuote(state, primaryRival.id, playerBeatRival);
            string h2hRecord     = RivalAthleteService.GetH2HRecord(state, primaryRival.id);

            sections.Add(new DebriefSection
            {
                label      = $"Rival: {primaryRival.displayName}",
                value      = $"{h2hRecord}",
                context    = $"\"{rivalReaction}\"",
                isHighlight = playerBeatRival,
                accentColor = RivalAthleteService.GetRivalryHeatLabel(primaryRival.rivalryHeat).StartsWith("FIERCE")
                    ? RunCyraDesignSystem.UrgencyHigh
                    : RunCyraDesignSystem.BroadcastPrimary,
            });
        }

        // 14 — Fan sentiment
        {
            var expectation   = FanEngagementService.BuildExpectation(state, meetTier);
            var (sentiment, fanDelta, fanNarrative) = FanEngagementService.CalculatePostRaceSentiment(
                state, finishTime, place, isPB, false, expectation);
            string sentimentLabel = FanEngagementService.GetSentimentLabel(sentiment);
            string deltaStr = fanDelta >= 0 ? $"+{fanDelta} fans" : $"{fanDelta} fans";

            sections.Add(new DebriefSection
            {
                label      = "Fan Reaction",
                value      = $"{sentimentLabel} — {deltaStr}",
                context    = fanNarrative,
                isHighlight = sentiment == FanEngagementService.FanSentiment.Ecstatic,
                accentColor = sentiment == FanEngagementService.FanSentiment.Ecstatic
                    ? RunCyraDesignSystem.PrestigeGold
                    : sentiment == FanEngagementService.FanSentiment.Angry
                        ? RunCyraDesignSystem.UrgencyHigh
                        : RunCyraDesignSystem.BroadcastDim,
            });
        }

        // 15 — Injury risk post-race assessment
        {
            var riskForecast = RunCyra.Career.InjuryRecoveryService.ForecastRisk(state);
            if (riskForecast.riskPercent > 10f)
            {
                sections.Add(new DebriefSection
                {
                    label      = "Injury Risk",
                    value      = $"{riskForecast.riskLabel} ({riskForecast.riskPercent:0}%)",
                    context    = riskForecast.recommendation,
                    isHighlight = riskForecast.riskPercent > 20f,
                    accentColor = riskForecast.riskPercent > 20f
                        ? RunCyraDesignSystem.UrgencyHigh
                        : RunCyraDesignSystem.UrgencyMid,
                });
            }
        }

        // 16 — Coach periodization assessment
        {
            var phase      = CoachAdvisorService.GetCurrentPhase(state);
            var adapt      = CoachAdvisorService.GetAdaptationFeedback(state);
            var loadWarn   = CoachAdvisorService.GetLoadManagementWarning(state);
            if (!string.IsNullOrEmpty(loadWarn) || adapt.progressPercent > 5f)
            {
                sections.Add(new DebriefSection
                {
                    label      = "Coach Assessment",
                    value      = $"{adapt.progressPercent:0}% to {SeasonProgressionService.GetCurrentTier(state)} standard",
                    context    = !string.IsNullOrEmpty(loadWarn) ? loadWarn : adapt.detail,
                    isHighlight = adapt.isOnTrack,
                    accentColor = adapt.isOnTrack ? RunCyraDesignSystem.BroadcastPrimary : RunCyraDesignSystem.UrgencyLow,
                });
            }
        }

        // ── Coach tip ─────────────────────────────────────────────────────────
        var coachTip = reward != null && !string.IsNullOrEmpty(reward.CoachTip)
            ? reward.CoachTip
            : BuildCoachTip(eventName, reactionTime, peakSpeed, finishTime, bestCombo);

        // ── CTAs ──────────────────────────────────────────────────────────────
        var (ctaLabels, ctaZones) = GetCTAsForResult(isPB, isWin, meetTier, state.injuryStatus);

        return new RaceDebrief
        {
            headline = headline,
            subHeadline = subHeadline,
            finishTimeDisplay = FormatFinishTime(finishTime) + resultUnit,
            medalDisplay = BuildMedalDisplay(medal),
            sections = sections,
            coachTip = coachTip,
            pbDeltaDisplay = pbDelta,
            isPB = isPB,
            isWin = isWin,
            windStatus = windStatusText,
            ctaLabels = ctaLabels,
            ctaZones = ctaZones,
            debriefTier = NormaliseTier(meetTier),
        };
    }

    /// Formats a finish time as "10.23" for sprints, "1:44.82" for 800m, "3:58.12" for mile/1500m.
    public static string FormatFinishTime(float seconds)
    {
        if (seconds <= 0f)
        {
            return "—";
        }

        if (seconds < 60f)
        {
            return $"{seconds:0.00}";
        }

        var minutes = Mathf.FloorToInt(seconds / 60f);
        var remainingSecs = seconds - minutes * 60f;
        return $"{minutes}:{remainingSecs:00.00}";
    }

    /// Formats a split time (same rules as FormatFinishTime).
    public static string FormatSplitTime(float seconds)
    {
        return FormatFinishTime(seconds);
    }

    /// Returns the color for a given reaction time.
    /// Green <0.150s, Cyan 0.150-0.165, Amber 0.165-0.180, Red >0.180 or <0.100 (DQ range).
    public static Color GetReactionColor(float reactionTime)
    {
        if (reactionTime < 0.100f)
        {
            return RunCyraDesignSystem.UrgencyHigh;   // DQ range — red
        }
        if (reactionTime < 0.150f)
        {
            return new Color(0.22f, 0.98f, 0.38f, 1f);   // green
        }
        if (reactionTime < 0.165f)
        {
            return RunCyraDesignSystem.BroadcastPrimary;   // cyan
        }
        if (reactionTime < 0.180f)
        {
            return RunCyraDesignSystem.UrgencyLow;   // amber
        }

        return RunCyraDesignSystem.UrgencyHigh;   // red — slow
    }

    /// Maps a best combo count to a rhythm quality label.
    public static string GetRhythmLabel(int bestCombo)
    {
        if (bestCombo >= 12) return "Flawless";
        if (bestCombo >= 9)  return "Elite";
        if (bestCombo >= 7)  return "Strong";
        if (bestCombo >= 5)  return "Consistent";
        if (bestCombo >= 3)  return "Developing";
        return "Scattered";
    }

    /// Returns contextual placement copy appropriate to tier.
    public static string GetPlacementContext(int place, string meetTier)
    {
        string tierNorm = (meetTier ?? "local").ToLowerInvariant();
        return (place, tierNorm) switch
        {
            (1, "world") => "World Champion!",
            (1, "continental") => "Continental Champion!",
            (1, "national") => "National Champion!",
            (1, _) => "Race Winner",
            (2, "world") => "World Silver Medallist",
            (2, "continental") => "Continental Silver Medallist",
            (2, "national") => "National Medallist",
            (2, _) => "Runner Up",
            (3, "world") => "World Bronze Medallist",
            (3, "continental") => "Continental Bronze Medallist",
            (3, "national") => "National Medallist",
            (3, _) => "Top Local Result",
            (<= 8, "world") => "World Finals Appearance",
            (<= 8, "continental") => "Continental Finals",
            (<= 8, "national") => "National Finalist",
            _ => $"Finished P{place}",
        };
    }

    /// Generates a coaching tip based on the race data.
    public static string BuildCoachTip(string eventName, float reactionTime, float peakSpeed, float finishTime, int bestCombo)
    {
        // ── Field events: LJ / TJ ─────────────────────────────────────────────
        string evNorm = (eventName ?? string.Empty).ToUpperInvariant();
        bool isField = evNorm == "LJ" || evNorm == "LONG JUMP" || evNorm == "TJ" || evNorm == "TRIPLE JUMP";
        if (isField)
        {
            var board = FieldEventScoreboardService.GetPlayerBoard();
            int validCount = CountValidAttempts(board);
            bool isTJ = evNorm == "TJ" || evNorm.Contains("TRIPLE");

            if (validCount == 0)
                return "All fouls this session — focus on shortening your penultimate stride so your foot hits the board cleanly.";

            if (validCount <= 2)
                return isTJ
                    ? "Too many fouls reducing your scoring attempts. Nail the hop takeoff precision above everything else."
                    : "Foul rate was high. Shorten the penultimate stride and aim to see daylight behind the board.";

            if (peakSpeed < 8.5f)
                return "Approach speed was below target. Sprint drills and top-end speed work will add metres on the runway.";

            if (bestCombo <= 3)
                return "Approach rhythm broke down before the board. Stay tall and keep accelerating through the last 10 m of the run-up.";

            if (board.bestMark > 0f && board.bestAttempt >= 4)
                return "Your best jump came late in the session — keep applying that energy from attempt 1 to maximise every opportunity.";

            if (validCount == FieldEventScoreboardService.MaxAttempts)
                return isTJ
                    ? "Clean session — zero fouls! Now focus on the step phase, which drives the most variance in triple jump distance."
                    : "Zero fouls — excellent board discipline! The next PB will come from sharpening posture in the hitch-kick.";

            return isTJ
                ? "Solid session. Drive the knee explosively on the hop to build rhythm for the step and jump phases."
                : "Good jump. Hold the hitch-kick posture longer in flight and drive heels forward aggressively on landing.";
        }

        // ── Track events ─────────────────────────────────────────────────────
        var isMiddleDistance = IsMiddleDistance(eventName);

        if (reactionTime < 0.100f)
        {
            return "Your start was in the false-start zone. Focus on reacting to the gun, not anticipating it.";
        }

        if (reactionTime >= 0.180f)
        {
            return isMiddleDistance
                ? "Your positioning off the gun cost you valuable track space. Move with the field early."
                : "Late off the blocks — work explosive start drills with the coach. Every hundredth counts.";
        }

        if (bestCombo <= 3)
        {
            return isMiddleDistance
                ? "Your pacing rhythm was disrupted. Work on maintaining consistent stride frequency through the middle laps."
                : "Rhythm was scattered — consistency compounds across 100 m. Try tap training at threshold pace.";
        }

        if (peakSpeed < 9.5f && !isMiddleDistance)
        {
            return "Peak speed was below target. Gym strength sessions will raise your top-end velocity ceiling.";
        }

        if (peakSpeed < 9.5f && isMiddleDistance)
        {
            return "Your finishing kick was limited. VO2-max intervals will build the capacity to accelerate late in the race.";
        }

        if (bestCombo >= 9 && reactionTime < 0.150f)
        {
            return "Elite execution — reaction, rhythm, and speed all clicked. Sustain this intensity going into the next block.";
        }

        if (bestCombo >= 7)
        {
            return "Strong rhythm — a clean start or slightly higher peak speed will bring the next personal best.";
        }

        // Generic positive tip
        return "Solid run. Review the split breakdown and identify where the next tenth of a second will come from.";
    }

    /// Counts the number of valid (non-foul, non-not-taken) attempts on a board.
    private static int CountValidAttempts(FieldEventScoreboardService.AthleteBoard board)
    {
        int count = 0;
        foreach (var a in board.attempts)
        {
            if (a.result == FieldEventScoreboardService.AttemptResult.Valid ||
                a.result == FieldEventScoreboardService.AttemptResult.NoMark)
                count++;
        }
        return count;
    }

    /// Returns CTA labels and zones for the finish panel.
    public static (List<string> labels, List<string> zones) GetCTAsForResult(
        bool isPB, bool isWin, string meetTier, string injuryStatus)
    {
        var labels = new List<string>();
        var zones = new List<string>();

        // Always present
        labels.Add("Run Again");
        zones.Add("stadium");

        labels.Add("Return to Campus");
        zones.Add("campus");

        // Conditional additions
        if (isPB)
        {
            labels.Add("Visit Lab");
            zones.Add("lab");
        }

        if (isWin)
        {
            labels.Add("Museum");
            zones.Add("museum");
        }

        // Show Recovery CTA for any injury grade above "healthy"
        if (!string.IsNullOrEmpty(injuryStatus) &&
            !string.Equals(injuryStatus, "healthy", StringComparison.OrdinalIgnoreCase))
        {
            labels.Add("Recovery");
            zones.Add("recovery");
        }

        // Kit unlock — caller can set this flag; we use a sentinel check on meetTier for world wins
        var newKitUnlocked = isWin && (string.Equals(meetTier, "world",   StringComparison.OrdinalIgnoreCase) ||
                                        string.Equals(meetTier, "diamond", StringComparison.OrdinalIgnoreCase));
        if (newKitUnlocked)
        {
            labels.Add("Shop");
            zones.Add("shop");
        }

        return (labels, zones);
    }

    // ── PRIVATE HELPERS ───────────────────────────────────────────────────────

    private static RaceDebrief BuildFallbackDebrief(string eventName, float finishTime, string meetTier)
    {
        string evNFb     = (eventName ?? string.Empty).ToUpperInvariant();
        bool isFieldFb   = evNFb == "LJ" || evNFb == "LONG JUMP" || evNFb == "TJ" || evNFb == "TRIPLE JUMP";
        bool isMiddleFb  = !isFieldFb && (evNFb == "800M" || evNFb == "1500M" || finishTime >= 60f);
        string unitFb    = isFieldFb ? "m" : isMiddleFb ? "" : "s";
        return new RaceDebrief
        {
            headline = "RACE COMPLETE",
            subHeadline = eventName ?? string.Empty,
            finishTimeDisplay = FormatFinishTime(finishTime) + unitFb,
            medalDisplay = string.Empty,
            sections = new List<DebriefSection>(),
            coachTip = "Review your performance in the lab.",
            pbDeltaDisplay = string.Empty,
            isPB = false,
            isWin = false,
            windStatus = "—",
            ctaLabels = new List<string> { "Run Again", "Return to Campus" },
            ctaZones = new List<string> { "stadium", "campus" },
            debriefTier = NormaliseTier(meetTier),
        };
    }

    private static string BuildHeadline(int place, string medal, bool isPB, string eventName)
    {
        if (place == 1 && !string.IsNullOrEmpty(medal))
        {
            return $"WINNER — {eventName?.ToUpper() ?? "RACE"}";
        }
        if (place <= 3 && !string.IsNullOrEmpty(medal))
        {
            return $"{medal.ToUpper()} — P{place} {eventName?.ToUpper() ?? "RACE"}";
        }
        if (isPB)
        {
            return $"PERSONAL BEST — {eventName?.ToUpper() ?? "RACE"}";
        }
        return $"RACE COMPLETE — {eventName?.ToUpper() ?? "RACE"} P{place}";
    }

    private static string BuildSubHeadline(WorldGameState state, int place, string meetTier, bool isPB)
    {
        var phaseDisplay = CareerNarrativeService.GetPhaseDisplayName(state.careerPhase);
        var coreText = $"{state.athleteName} · {phaseDisplay} · Season {state.season}, Week {state.seasonWeek}";
        if (isPB)
        {
            return coreText + " · Personal Best";
        }
        if (place <= 3)
        {
            return coreText + $" · {GetPlacementContext(place, meetTier)}";
        }
        return coreText;
    }

    private static string BuildMedalDisplay(string medal)
    {
        return medal switch
        {
            "Gold" => "GOLD MEDAL",
            "Silver" => "SILVER MEDAL",
            "Bronze" => "BRONZE MEDAL",
            _ => string.Empty,
        };
    }

    private static string BuildWindStatus(float windMs, bool windLegal)
    {
        var sign = windMs >= 0f ? "+" : string.Empty;
        var legalText = windLegal ? "Legal" : "Not for record";
        return $"{sign}{windMs:0.0} m/s — {legalText}";
    }

    private static string FormatWeatherDisplay(string weatherId)
    {
        return weatherId switch
        {
            "clear" => "Clear",
            "rain" => "Rain",
            "cold" => "Cold",
            "heat" => "Heat / Humid",
            "wind" => "Windy",
            "overcast" => "Overcast",
            _ => weatherId,
        };
    }

    private static string WindConditionNote(float windMs, string weatherId)
    {
        if (weatherId == "rain")
        {
            return "Wet track — reduced grip";
        }
        if (weatherId == "heat")
        {
            return "High humidity — energy cost elevated";
        }
        if (weatherId == "cold")
        {
            return "Cold air — warm-up critical";
        }
        if (Mathf.Abs(windMs) > 2.0f)
        {
            return windMs > 0f ? "Strong tailwind — aided mark" : "Headwind — conditions tough";
        }
        return "Neutral conditions";
    }

    private static string NormaliseTier(string meetTier)
    {
        // Maps 6 canonical tiers → 3 debrief styles used by the Flutter UI:
        //   "world"    — flagship presentation (podium graphics, world-record check)
        //   "national" — mid-tier presentation (national medal graphics)
        //   "local"    — entry-level presentation
        return meetTier switch
        {
            "diamond"     => "world",    // Diamond League = highest prestige
            "world"       => "world",
            "continental" => "national",
            "national"    => "national",
            "regional"    => "local",
            _             => "local",    // "local" and unknown
        };
    }

    private static SponsorData FindSponsorById(string sponsorId)
    {
        var catalog = GameDataProvider.Catalog;
        if (catalog?.sponsors == null || string.IsNullOrEmpty(sponsorId))
        {
            return null;
        }

        for (var i = 0; i < catalog.sponsors.Length; i++)
        {
            var sponsor = catalog.sponsors[i];
            if (sponsor != null && string.Equals(sponsor.sponsorId, sponsorId, StringComparison.OrdinalIgnoreCase))
            {
                return sponsor;
            }
        }

        return null;
    }

    private static bool IsMiddleDistance(string eventName)
    {
        if (string.IsNullOrEmpty(eventName))
        {
            return false;
        }

        return eventName.Contains("800") ||
               eventName.Contains("1500") ||
               eventName.Contains("mile") ||
               eventName.Contains("Mile") ||
               eventName.Contains("3000") ||
               eventName.Contains("5000") ||
               eventName.Contains("10000");
    }
}
