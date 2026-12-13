using UnityEngine;

namespace RunCyra.Race
{
    /// <summary>
    /// Pure-logic helpers for the live race telemetry HUD block: speed readout
    /// (m/s + km/h), stride cadence estimation and gap-to-rival formatting.
    /// Kept free of scene dependencies so every output is unit-testable.
    /// </summary>
    public static class RaceTelemetryService
    {
        // Cadence is read straight off the gait table the legs are driven by, so
        // the HUD can never report a step rate the athlete is not running at.
        // Keeping a second hand-written copy here is how the two drifted apart in
        // the first place.

        /// <summary>Estimated stride cadence in steps per minute for a given speed.</summary>
        public static float EstimateCadenceSpm(float speedMs)
            => RunCyra.Athlete.AthleteProceduralAnimation.StepsPerSecondAt(Mathf.Max(0f, speedMs)) * 60f;

        /// <summary>
        /// Formats the gap to the best rival. Positive <paramref name="gapMeters"/>
        /// means the player is ahead.
        /// </summary>
        public static string FormatGap(float gapMeters)
        {
            if (Mathf.Abs(gapMeters) < 0.05f)
            {
                return "LEVEL";
            }
            return gapMeters > 0f ? $"+{gapMeters:0.0} m" : $"{gapMeters:0.0} m";
        }

        /// <summary>
        /// Builds the multi-line metrics block shown in the race HUD.
        /// Pass a non-empty <paramref name="standingsLine"/> to append a live
        /// mini-leaderboard as the fourth line.
        /// </summary>
        public static string BuildMetricsBlock(
            float displayDistance, float targetDistance, float speedMs,
            int combo, string cue, float gapMeters, bool hasGap,
            string standingsLine = null,
            float dragCd = -1f, float dragForce = -1f, float aeroEfficiency = -1f,
            float leftPower = -1f, float rightPower = -1f, float tendonElasticity = -1f)
        {
            var kmh = speedMs * 3.6f;
            var cadence = EstimateCadenceSpm(speedMs);
            var line1 = hasGap
                ? $"Dist {displayDistance:0.0}/{targetDistance:0.#} m | Gap {FormatGap(gapMeters)}"
                : $"Dist {displayDistance:0.0}/{targetDistance:0.#} m";
            var line2 = $"Speed {speedMs:0.0} m/s ({kmh:0.0} km/h) | {cadence:0} spm";
            var line3 = $"Cue {cue} | Combo {combo}";
            
            string block = string.IsNullOrEmpty(standingsLine)
                ? $"{line1}\n{line2}\n{line3}"
                : $"{line1}\n{line2}\n{line3}\n{standingsLine}";

            if (dragCd >= 0f)
            {
                string aeroLine = $"Aero: {aeroEfficiency:0.0}% | Cd: {dragCd:0.00} | Drag: {dragForce:0.0}N";
                block += $"\n{aeroLine}";
            }

            if (leftPower >= 0f)
            {
                string bioLine = $"Leg Power: L {leftPower:0}W | R {rightPower:0}W | Recoil: {tendonElasticity * 100f:0}%";
                block += $"\n{bioLine}";
            }

            return block;
        }

        /// <summary>
        /// Builds a compact live leaderboard line, e.g.
        /// "1 Rivera · 2 YOU −0.4 · 3 Stone −1.2" — gaps are metres behind the leader.
        /// </summary>
        public static string BuildStandingsLine(
            float playerDistance,
            System.Collections.Generic.IReadOnlyList<float> rivalDistances,
            System.Collections.Generic.IReadOnlyList<string> rivalNames)
        {
            if (rivalDistances == null || rivalDistances.Count == 0)
            {
                return string.Empty;
            }

            var entries = new System.Collections.Generic.List<(string name, float dist)>
            {
                ("YOU", playerDistance),
            };
            for (var i = 0; i < rivalDistances.Count; i++)
            {
                var name = rivalNames != null && i < rivalNames.Count && !string.IsNullOrEmpty(rivalNames[i])
                    ? rivalNames[i]
                    : $"R{i + 1}";
                entries.Add((Shorten(name), rivalDistances[i]));
            }

            entries.Sort((a, b) => b.dist.CompareTo(a.dist));

            var leaderDist = entries[0].dist;
            var sb = new System.Text.StringBuilder(entries.Count * 16);
            for (var i = 0; i < entries.Count; i++)
            {
                if (i > 0)
                {
                    sb.Append(" · ");
                }
                sb.Append(i + 1).Append(' ').Append(entries[i].name);
                var behind = leaderDist - entries[i].dist;
                if (i > 0 && behind > 0.05f)
                {
                    sb.Append($" −{behind:0.0}");
                }
            }
            return sb.ToString();
        }

        private static string Shorten(string name)
        {
            return name.Length <= 8 ? name : name.Substring(0, 8);
        }
    }
}
