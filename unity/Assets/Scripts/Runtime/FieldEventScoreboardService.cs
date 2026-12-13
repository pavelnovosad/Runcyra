using System.Collections.Generic;
using UnityEngine;
using RunCyra;

/// <summary>
/// Manages the 6-attempt display board for Long Jump and Triple Jump events.
///
/// Mirrors the real-world field event scoreboard format:
///   ┌──────┬──────┬──────┬──────┬──────┬──────┬─────────┐
///   │ ATH  │  1   │  2   │  3   │  4   │  5   │  BEST   │
///   ├──────┼──────┼──────┼──────┼──────┼──────┼─────────┤
///   │  A   │ 7.85 │ FOUL │ 8.12 │  —   │  —   │ 8.12 PB │
///   │  B   │ 7.42 │ 7.56 │  —   │  —   │  —   │  7.56   │
///   └──────┴──────┴──────┴──────┴──────┴──────┴─────────┘
///
/// Each attempt is marked as: distance (metres), FOUL, X (valid with no mark), or — (not taken).
/// Wind reading stored per attempt for eligibility (±2.0 m/s = legal).
///
/// The service:
///   – Records player attempts via RecordPlayerAttempt()
///   – Records simulated opponent attempts via RecordOpponentAttempt()
///   – Calculates current standings (best legal mark per athlete)
///   – Builds a Flutter-bridge-ready JSON dict via BuildFlutterDict()
///   – Exposes a formatted summary string for LEDScoreboardAnimator
///
/// Max attempts: 6 (IAAF rule 11.1.3 — top 8 athletes get 6 attempts).
/// Wind legal threshold: ≤ +2.0 m/s per attempt.
/// </summary>
public static class FieldEventScoreboardService
{
    public const int MaxAttempts = 6;

    // ── Data structures ───────────────────────────────────────────────────────

    public enum AttemptResult { NotTaken, Valid, Foul, NoMark, Passed }

    public struct FieldAttempt
    {
        public AttemptResult result;
        public float         distance;    // metres; 0 if foul/no-mark
        public float         wind;        // m/s (positive = tail, negative = head)
        public bool          windLegal;   // wind ≤ +2.0 m/s
        public bool          isPB;        // personal best
        public bool          isWR;        // world record
    }

    public struct AthleteBoard
    {
        public string        athleteName;
        public bool          isPlayer;
        public FieldAttempt[] attempts;   // always MaxAttempts entries
        public float         bestMark;    // best legal distance (0 = no legal mark)
        public int           bestAttempt; // 1-based index of the best attempt (0 = none)
        public float         bestWind;    // wind reading at the best legal attempt (m/s)
        public bool          hasPB;
        public bool          hasWR;
    }

    // ── Board state ───────────────────────────────────────────────────────────

    private static readonly List<AthleteBoard> _boards = new();
    private static string _eventName   = "Long Jump";
    private static bool   _isTJ        = false;
    private static bool   _isFemale    = false;

    // ── Initialisation ────────────────────────────────────────────────────────

    /// <summary>
    /// Resets the scoreboard for a new field event session.
    /// Call at the start of each event (before any attempts).
    /// </summary>
    public static void BeginEvent(string eventName, bool isFemale,
        IList<string> athleteNames, string playerName = null)
    {
        _boards.Clear();
        _eventName = eventName ?? "Long Jump";
        string evN = _eventName.ToUpperInvariant();
        _isTJ     = evN == "TJ" || evN.Contains("TRIPLE");
        _isFemale = isFemale;

        for (int i = 0; i < (athleteNames?.Count ?? 0); i++)
        {
            string name    = athleteNames![i] ?? $"Athlete {i + 1}";
            bool   player  = string.Equals(name, playerName, System.StringComparison.OrdinalIgnoreCase);
            _boards.Add(new AthleteBoard
            {
                athleteName   = name,
                isPlayer      = player,
                attempts      = new FieldAttempt[MaxAttempts],
                bestMark      = 0f,
                bestAttempt   = 0,
                hasPB         = false,
                hasWR         = false,
            });
            // Initialise all attempts to NotTaken
            for (int a = 0; a < MaxAttempts; a++)
                _boards[i].attempts[a] = new FieldAttempt { result = AttemptResult.NotTaken };
        }
    }

    // ── Recording attempts ────────────────────────────────────────────────────

    /// <summary>
    /// Records a player attempt.
    /// <paramref name="attemptNumber"/> is 1-based (1–6).
    /// <paramref name="distance"/> is metres; ≤0 implies foul.
    /// <paramref name="isFoul"/> overrides distance to mark as foul.
    /// </summary>
    public static FieldAttempt RecordPlayerAttempt(int attemptNumber, float distance,
        float wind, bool isFoul, WorldGameState state = null)
    {
        if (attemptNumber < 1 || attemptNumber > MaxAttempts) return default;

        int playerIdx = FindPlayerIndex();
        if (playerIdx < 0) return default;

        bool windLegal = wind <= 2.0f;
        bool isValid   = !isFoul && distance > 0f;
        float pbValue  = GetPersonalBest(state);
        bool   isPB    = isValid && windLegal && distance > pbValue && pbValue > 0f;
        float  wrBase  = WorldRecordRegistry.GetBaselineWR(_eventName, _isFemale);
        bool   isWR    = isValid && windLegal && distance > wrBase + 0.005f;

        var attempt = new FieldAttempt
        {
            result     = isFoul ? AttemptResult.Foul : (isValid ? AttemptResult.Valid : AttemptResult.NoMark),
            distance   = isValid ? distance : 0f,
            wind       = wind,
            windLegal  = windLegal,
            isPB       = isPB,
            isWR       = isWR,
        };

        var board = _boards[playerIdx];
        board.attempts[attemptNumber - 1] = attempt;
        board = _UpdateBestMark(board);
        _boards[playerIdx] = board;

        GameLog.Log($"[FieldEventScoreboard] Player attempt {attemptNumber}: " +
                  $"{(isFoul ? "FOUL" : $"{distance:0.00}m")} wind={wind:+0.0;-0.0} " +
                  $"PB={isPB} WR={isWR}");
        return attempt;
    }

    /// <summary>
    /// Records a simulated opponent attempt.
    /// <paramref name="athleteIndex"/> is 0-based among all athletes on the board.
    /// </summary>
    public static void RecordOpponentAttempt(int athleteIndex, int attemptNumber,
        float distance, float wind, bool isFoul)
    {
        if (athleteIndex < 0 || athleteIndex >= _boards.Count) return;
        if (attemptNumber < 1 || attemptNumber > MaxAttempts) return;

        bool windLegal = wind <= 2.0f;
        bool isValid   = !isFoul && distance > 0f;

        var attempt = new FieldAttempt
        {
            result    = isFoul ? AttemptResult.Foul : (isValid ? AttemptResult.Valid : AttemptResult.NoMark),
            distance  = isValid ? distance : 0f,
            wind      = wind,
            windLegal = windLegal,
        };

        var board = _boards[athleteIndex];
        board.attempts[attemptNumber - 1] = attempt;
        board = _UpdateBestMark(board);
        _boards[athleteIndex] = board;
    }

    // ── Standings ─────────────────────────────────────────────────────────────

    /// <summary>
    /// Returns the current standings sorted by best legal mark (highest first).
    /// Ties are broken by second-best mark.
    /// </summary>
    public static List<AthleteBoard> GetStandings()
    {
        var sorted = new List<AthleteBoard>(_boards);
        sorted.Sort((a, b) =>
        {
            int cmp = b.bestMark.CompareTo(a.bestMark);
            if (cmp != 0) return cmp;
            // Tiebreak: second-best mark
            return GetSecondBest(b).CompareTo(GetSecondBest(a));
        });
        return sorted;
    }

    /// <summary>Returns the current place (1-based) of the player.</summary>
    public static int GetPlayerPlace()
    {
        var standings = GetStandings();
        for (int i = 0; i < standings.Count; i++)
            if (standings[i].isPlayer) return i + 1;
        return _boards.Count;
    }

    /// <summary>Returns the player's board, or a default if not found.</summary>
    public static AthleteBoard GetPlayerBoard()
    {
        int idx = FindPlayerIndex();
        return idx >= 0 ? _boards[idx] : default;
    }

    // ── Display helpers ───────────────────────────────────────────────────────

    /// <summary>
    /// Checks whether the given event name is a vertical jump (High Jump / Pole Vault).
    /// </summary>
    public static bool IsVerticalJump(string eventName)
    {
        if (string.IsNullOrEmpty(eventName)) return false;
        string ev = eventName.ToUpperInvariant();
        return ev.Contains("HIGH") || ev == "HJ" || ev.Contains("POLE") || ev == "PV";
    }

    /// <summary>
    /// Formats an attempt result into official World Athletics scorecard notation.
    /// 'O' for cleared height / valid, 'X' for knocked bar / foul / failure,
    /// '-' for passed height, '—' for not yet taken.
    /// </summary>
    public static string FormatAttemptSymbol(AttemptResult result)
    {
        return result switch
        {
            AttemptResult.Valid   => "O",
            AttemptResult.Foul    => "X",
            AttemptResult.NoMark  => "X",
            AttemptResult.Passed  => "-",
            _                     => "—"
        };
    }

    /// <summary>
    /// Formats an attempt for display on the LED scoreboard or HUD.
    /// For horizontal events: returns "8.05" for a valid jump, "FOUL" for a foul, "—" for not taken.
    /// For vertical jumps (or when verticalNotation is true): returns "O", "X", "-", or "—".
    /// </summary>
    public static string FormatAttempt(FieldAttempt attempt, bool verticalNotation = false)
    {
        if (verticalNotation || IsVerticalJump(_eventName))
        {
            return FormatAttemptSymbol(attempt.result);
        }

        return attempt.result switch
        {
            AttemptResult.Valid    => $"{attempt.distance:0.00}",
            AttemptResult.Foul     => "FOUL",
            AttemptResult.NoMark   => "X",
            AttemptResult.Passed   => "-",
            _                      => "—",
        };
    }

    /// <summary>
    /// Builds a single-line scoreboard row for an athlete.
    /// E.g. "JONES   7.85  FOUL  8.12  —     —     —    | BEST: 8.12m PB"
    /// </summary>
    public static string BuildBoardRow(AthleteBoard board)
    {
        var sb = new System.Text.StringBuilder();
        sb.Append($"{board.athleteName,-10}");
        for (int i = 0; i < MaxAttempts; i++)
        {
            string cell = i < board.attempts.Length
                ? $"{FormatAttempt(board.attempts[i]),-7}"
                : "—      ";
            sb.Append(cell);
        }
        string best = board.bestMark > 0f ? $"{board.bestMark:0.00}m" : "NM";
        if (board.hasPB) best += " PB";
        if (board.hasWR) best += " WR";
        sb.Append($"| {best}");
        return sb.ToString();
    }

    /// <summary>
    /// Builds a full scoreboard string for the LED display (standings order).
    /// </summary>
    public static string BuildFullScoreboard()
    {
        var standings = GetStandings();
        var sb = new System.Text.StringBuilder();
        sb.AppendLine($"  ── {_eventName.ToUpperInvariant()} RESULTS ──");
        foreach (var board in standings)
            sb.AppendLine(BuildBoardRow(board));
        return sb.ToString();
    }

    // ── Flutter bridge serialization ──────────────────────────────────────────

    /// <summary>
    /// Builds a Flutter-bridge-compatible dictionary for this session's scoreboard.
    /// Include in the race_finish or field_attempt_result payload.
    /// </summary>
    public static System.Collections.Generic.Dictionary<string, object> BuildFlutterDict()
    {
        var standings = GetStandings();
        var athletes  = new System.Collections.Generic.List<object>();

        foreach (var board in standings)
        {
            var attempts = new System.Collections.Generic.List<object>();
            for (int i = 0; i < board.attempts.Length; i++)
            {
                var a = board.attempts[i];
                attempts.Add(new System.Collections.Generic.Dictionary<string, object>
                {
                    ["index"]     = i + 1,
                    ["result"]    = a.result.ToString().ToLowerInvariant(),
                    ["distance"]  = a.distance,
                    ["wind"]      = a.wind,
                    ["windLegal"] = a.windLegal,
                    ["isPB"]      = a.isPB,
                    ["isWR"]      = a.isWR,
                    ["display"]   = FormatAttempt(a),
                    ["symbol"]    = FormatAttemptSymbol(a.result),
                });
            }

            athletes.Add(new System.Collections.Generic.Dictionary<string, object>
            {
                ["athleteName"] = board.athleteName,
                ["isPlayer"]    = board.isPlayer,
                ["bestMark"]    = board.bestMark,
                ["bestAttempt"] = board.bestAttempt,
                ["hasPB"]       = board.hasPB,
                ["hasWR"]       = board.hasWR,
                ["attempts"]    = attempts,
            });
        }

        return new System.Collections.Generic.Dictionary<string, object>
        {
            ["eventName"]   = _eventName,
            ["isTJ"]        = _isTJ,
            ["isVertical"]  = IsVerticalJump(_eventName),
            ["isFemale"]    = _isFemale,
            ["standings"]   = athletes,
            ["playerPlace"] = GetPlayerPlace(),
        };
    }

    // ── Private helpers ───────────────────────────────────────────────────────

    private static int FindPlayerIndex()
    {
        for (int i = 0; i < _boards.Count; i++)
            if (_boards[i].isPlayer) return i;
        return -1;
    }

    private static AthleteBoard _UpdateBestMark(AthleteBoard board)
    {
        float best     = 0f;
        int   bestIdx  = 0;
        float bestWind = 0f;
        bool  hasPB    = false;
        bool  hasWR    = false;

        for (int i = 0; i < board.attempts.Length; i++)
        {
            var a = board.attempts[i];
            if (a.result != AttemptResult.Valid || !a.windLegal) continue;
            if (a.distance > best)
            {
                best     = a.distance;
                bestIdx  = i + 1;
                bestWind = a.wind;
            }
            if (a.isPB) hasPB = true;
            if (a.isWR) hasWR = true;
        }

        board.bestMark    = best;
        board.bestAttempt = bestIdx;
        board.bestWind    = bestWind;
        board.hasPB       = hasPB;
        board.hasWR       = hasWR;
        return board;
    }

    private static float GetSecondBest(AthleteBoard board)
    {
        float best1 = 0f, best2 = 0f;
        foreach (var a in board.attempts)
        {
            if (a.result != AttemptResult.Valid || !a.windLegal) continue;
            if (a.distance >= best1) { best2 = best1; best1 = a.distance; }
            else if (a.distance > best2) best2 = a.distance;
        }
        return best2;
    }

    private static float GetPersonalBest(WorldGameState state)
    {
        if (state?.personalRecords == null) return 0f;
        foreach (var pr in state.personalRecords)
        {
            if (pr.bestTime > 0f &&
                string.Equals(pr.eventName, _eventName, System.StringComparison.OrdinalIgnoreCase))
                return pr.bestTime;
        }
        return 0f;
    }
}
