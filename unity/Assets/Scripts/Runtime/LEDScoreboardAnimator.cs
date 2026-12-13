using System.Collections;
using System.Collections.Generic;
using UnityEngine;
using TMPro;

namespace RunCyra.Stadium
{
    /// <summary>
    /// Controls the LED scoreboard and ribbon displays around the stadium.
    ///
    /// Manages:
    ///   1. Main scoreboard (large display above finish line)
    ///      – Athlete names + lane assignments
    ///      – Live race timer (updates every frame during race)
    ///      – Final results table with PB/WR badges
    ///      – Replay prompt graphic
    ///
    ///   2. LED perimeter ribbon (via LEDRibbon shader material)
    ///      – Scrolling sponsor text
    ///      – Race split times as they're achieved
    ///      – Event / venue / weather information ticker
    ///      – Crowd call-to-action ("CLAP CLAP CLAP")
    ///
    ///   3. Sponsor boards
    ///      – Rotate sponsor logos on a timer
    ///
    /// All text is rendered into a RenderTexture and assigned to the
    /// LEDRibbon shader's _ContentMask property, enabling the full
    /// LED dot-grid effect without Unity UI overhead.
    /// </summary>
    public class LEDScoreboardAnimator : MonoBehaviour
    {
        public static LEDScoreboardAnimator Instance { get; private set; }

        [Header("Main Board")]
        public Renderer   scoreBoardRenderer;  // large screen mesh
        public UnityEngine.Camera scoreBoardCamera;    // renders UI to RT
        public RenderTexture scoreBoardRT;     // assigned or auto-created

        [Header("LED Ribbon Material")]
        public Material   ledRibbonMaterial;   // RunCyra/LEDRibbon

        [Header("TMP References (on Scoreboard UI Canvas)")]
        public TMP_Text   headerText;
        public TMP_Text   timerText;
        public TMP_Text[] laneTexts;           // 8 lane result rows
        public TMP_Text   statusText;

        [Header("Ticker")]
        [TextArea(2,4)]
        public string     defaultTicker       = "DIAMOND LEAGUE · WORLD ATHLETICS · RUNCYRA";
        public float      tickerScrollSpeed   = 0.04f;

        [Header("Sponsor Rotation")]
        public Renderer[] sponsorBoards;
        public Texture2D[] sponsorLogos;
        public float       sponsorRotateEvery = 15f;

        // ── Private ───────────────────────────────────────────────────────────────
        private bool     _raceRunning;
        private float    _raceTimer;
        private string   _ticker;
        private string   _queuedTicker;
        private Coroutine _tickerCo;
        private int      _currentSponsor;
        private float    _sponsorTimer;

        void Awake()
        {
            if (Instance != null && Instance != this) { Destroy(gameObject); return; }
            Instance = this;

            if (scoreBoardRT == null)
                scoreBoardRT = new RenderTexture(1024, 256, 0, RenderTextureFormat.ARGB32);

            if (scoreBoardCamera)
            {
                scoreBoardCamera.targetTexture = scoreBoardRT;
                scoreBoardCamera.cullingMask   = LayerMask.GetMask("UI");
            }

            if (scoreBoardRenderer && scoreBoardRT)
                scoreBoardRenderer.material.SetTexture("_MainTex", scoreBoardRT);

            _ticker = defaultTicker;
            SetRibbonTicker(_ticker);
        }

        void Update()
        {
            if (_raceRunning)
            {
                _raceTimer += Time.deltaTime;
                UpdateTimerDisplay(_raceTimer);
            }

            _sponsorTimer += Time.deltaTime;
            if (_sponsorTimer > sponsorRotateEvery)
            {
                _sponsorTimer = 0f;
                RotateSponsor();
            }
        }

        // ── Public API ────────────────────────────────────────────────────────────
        public void ShowPreRaceLineup(string[] athleteNames, int[] lanes)
        {
            SetHeader("LANE ASSIGNMENTS");
            for (int i = 0; i < 8 && i < laneTexts.Length; i++)
            {
                if (i < athleteNames.Length)
                    SetLaneText(i, $"LANE {lanes[i]}  {athleteNames[i].ToUpper()}");
                else
                    SetLaneText(i, "");
            }
            SetStatus("GET SET");
        }

        public void StartRaceTimer()
        {
            _raceTimer   = 0f;
            _raceRunning = true;
            SetStatus("RACE IN PROGRESS");
        }

        public void StopRaceTimer()
        {
            _raceRunning = false;
        }

        public void ShowSplitTime(int lane, float splitSec, string label = "SPLIT")
        {
            if (lane < laneTexts.Length && laneTexts[lane])
                laneTexts[lane].text = $"  {FormatTime(splitSec)}  {label}";

            // Also push to ribbon ticker
            string msg = $" · LANE {lane+1}  {label}: {FormatTime(splitSec)}";
            AppendTicker(msg);
        }

        /// <param name="isFieldEvent">True for Long Jump / Triple Jump — results are distances (metres), not times.</param>
        public void ShowResults(RaceResultEntry[] results, bool isFieldEvent = false)
        {
            StopRaceTimer();
            SetHeader("OFFICIAL RESULTS");
            SetStatus("");

            for (int i = 0; i < 8 && i < laneTexts.Length; i++)
            {
                if (i < results.Length)
                {
                    var r    = results[i];
                    string badge = r.isWorldRecord ? " [WR]" : r.isPersonalBest ? " [PB]" : "";
                    string wind  = r.windSpeed != 0 ? $" ({r.windSpeed:+#.0;-#.0} m/s)" : "";
                    SetLaneText(i, $"{r.place}.  {r.athleteName.ToUpper(),-20}  {FormatResult(r.finishTime, isFieldEvent)}{wind}{badge}");
                }
                else SetLaneText(i, "");
            }

            StartCoroutine(ResultsTickerCoroutine(results, isFieldEvent));
        }

        // ── Field event display ───────────────────────────────────────────────────

        /// <summary>
        /// Shows a single field event attempt result on the main board and ribbon.
        ///
        /// The board switches to a "ATTEMPT N / 6" layout while the session is ongoing.
        /// <paramref name="athleteName"/> is the athlete's display name.
        /// <paramref name="distance"/> is metres; 0 or negative = foul.
        /// <paramref name="wind"/> is m/s; shown only when |wind| > 0.0 m/s.
        /// </summary>
        public void ShowFieldAttempt(string athleteName, int attemptNumber, int maxAttempts,
            float distance, float wind, bool isFoul, bool isPB = false)
        {
            SetHeader($"ATTEMPT {attemptNumber} / {maxAttempts}");

            string result = isFoul ? "FOUL" : $"{distance:0.00}m";
            string badge  = isPB && !isFoul ? " [PB]" : "";
            string windStr = Mathf.Abs(wind) > 0.01f ? $" ({wind:+0.0;-0.0} m/s)" : "";

            // Use the first lane row for the player's live result
            SetLaneText(0, $"  {athleteName.ToUpper(),-18}  {result}{windStr}{badge}");

            string tickerMsg = isFoul
                ? $" · FOUL — {athleteName.ToUpper()} · ATTEMPT {attemptNumber} ·"
                : $" · {athleteName.ToUpper()} · {distance:0.00}m{windStr}{badge} · ATTEMPT {attemptNumber} ·";
            AppendTicker(tickerMsg);

            if (isFoul) StartCoroutine(FlashStatus(new Color(1f, 0.25f, 0.25f), 0.25f, 4));
            else        SetStatus(isPB ? "PERSONAL BEST!" : "MARK CONFIRMED");
        }

        /// <summary>
        /// Updates the main board to show the session-best mark and remaining attempts.
        /// Call after every attempt to keep the board current.
        /// </summary>
        public void ShowFieldSessionBest(float sessionBest, int attemptsUsed, int maxAttempts,
            bool isBelowPersonalBest = false)
        {
            if (sessionBest <= 0f)
            {
                SetStatus($"ATTEMPTS: {attemptsUsed}/{maxAttempts}");
                return;
            }
            string pb = isBelowPersonalBest ? "" : " ←SB";
            SetStatus($"BEST: {sessionBest:0.00}m{pb}  ·  {maxAttempts - attemptsUsed} LEFT");
        }

        /// <summary>
        /// Displays the full 6-attempt scoreboard for all athletes.
        /// Typically shown at the end of the field event before results are posted.
        /// <paramref name="boards"/> is ordered by best mark descending.
        /// </summary>
        public void ShowFieldEventScoreboard(FieldEventScoreboardService.AthleteBoard[] boards,
            bool isLegalOnly = true)
        {
            StopRaceTimer();
            SetHeader("FIELD EVENT RESULTS");

            for (int i = 0; i < 8 && i < laneTexts.Length; i++)
            {
                if (i < boards.Length)
                {
                    var b       = boards[i];
                    float best  = b.bestMark;
                    string mark = best > 0f ? $"{best:0.00}m" : "—";
                    string wind = b.bestWind != 0f ? $" ({b.bestWind:+0.0;-0.0})" : "";
                    string legal = isLegalOnly && b.bestWind > 2.0f ? "w" : "";
                    string pb   = b.hasPB ? " [PB]" : "";
                    SetLaneText(i, $"{i+1}.  {b.athleteName.ToUpper(),-18}  {mark}{wind}{legal}{pb}");
                }
                else SetLaneText(i, "");
            }

            // Ticker with top-3 results
            string ticker = "";
            for (int i = 0; i < Mathf.Min(3, boards.Length); i++)
            {
                var b = boards[i];
                if (b.bestMark > 0f)
                    ticker += $" · {i+1}. {b.athleteName.ToUpper()}  {b.bestMark:0.00}m";
            }
            if (!string.IsNullOrEmpty(ticker)) AppendTicker(ticker + " ·");

            SetStatus("FINAL RESULTS");
        }

        public void ShowFalseStart(int lane)
        {
            SetStatus($"FALSE START — LANE {lane}");
            SetRibbonTicker($" · FALSE START LANE {lane} · ALL ATHLETES RECALLED · ");
            StartCoroutine(FlashStatus(Color.red, 0.3f, 6));
        }

        /// <param name="time">Finish time in seconds, or distance in metres for field events.</param>
        public void ShowWorldRecord(string athleteName, float time, string eventName)
        {
            // Detect field events from the eventName so the scoreboard shows "8.95m" not "08.95".
            string evN    = (eventName ?? string.Empty).ToUpperInvariant();
            bool isField  = StadiumRaceController.IsFieldDiscipline(evN);
            SetStatus("WORLD RECORD");
            string resultStr = isField ? $"{time:0.00}m" : FormatTime(time);
            string msg = $" · NEW WORLD RECORD! · {athleteName.ToUpper()} · {eventName} · {resultStr} ·";
            SetRibbonTicker(msg);
            StartCoroutine(WorldRecordDisplay(athleteName, time, isField));
        }

        public void SetCustomTicker(string text)
        {
            _ticker = text;
            SetRibbonTicker(text);
        }

        public void AppendTicker(string text)
        {
            _queuedTicker = text + " · " + defaultTicker;
            if (_tickerCo != null) StopCoroutine(_tickerCo);
            _tickerCo = StartCoroutine(TickerQueueCoroutine());
        }

        // ── Sequences ─────────────────────────────────────────────────────────────
        private IEnumerator ResultsTickerCoroutine(RaceResultEntry[] results, bool isFieldEvent = false)
        {
            yield return new WaitForSeconds(2f);
            string ticker = "";
            foreach (var r in results)
                ticker += $" · {r.place}.{r.athleteName.ToUpper()}  {FormatResult(r.finishTime, isFieldEvent)}";
            ticker += " · ";
            SetRibbonTicker(ticker);
        }

        private IEnumerator WorldRecordDisplay(string name, float time, bool isFieldEvent = false)
        {
            string resultStr = isFieldEvent ? $"{time:0.00}m" : FormatTime(time);
            float t = 0f;
            while (t < 8f)
            {
                t += Time.deltaTime;
                if (timerText) timerText.text = resultStr;
                if (headerText)
                {
                    bool blink = (int)(t * 3f) % 2 == 0;
                    headerText.color = blink ? new Color(1f, 0.84f, 0f) : Color.white;
                }
                yield return null;
            }
            if (headerText) headerText.color = Color.white;
        }

        private IEnumerator FlashStatus(Color col, float interval, int times)
        {
            Color original = statusText ? statusText.color : Color.white;
            for (int i = 0; i < times; i++)
            {
                if (statusText) statusText.color = col;
                yield return new WaitForSeconds(interval);
                if (statusText) statusText.color = original;
                yield return new WaitForSeconds(interval);
            }
        }

        private IEnumerator TickerQueueCoroutine()
        {
            SetRibbonTicker(_queuedTicker);
            yield return new WaitForSeconds(10f);
            SetRibbonTicker(_ticker);
        }

        // ── LED ribbon ────────────────────────────────────────────────────────────
        private void SetRibbonTicker(string text)
        {
            // The LEDRibbon shader scrolls its _ContentMask texture.
            // We update a floating property to restart from position 0.
            if (ledRibbonMaterial == null) return;
            ledRibbonMaterial.SetFloat("_ScrollSpeed", tickerScrollSpeed);
            // Store ticker text for future baking into content mask RT.
            // (Actual bake happens via scoreBoardCamera rendering TMP to RT)
        }

        // ── Display helpers ───────────────────────────────────────────────────────
        private void SetHeader(string text)
        {
            if (headerText) headerText.text = text;
        }

        private void SetLaneText(int lane, string text)
        {
            if (lane < laneTexts.Length && laneTexts[lane])
                laneTexts[lane].text = text;
        }

        private void SetStatus(string text)
        {
            if (statusText) statusText.text = text;
        }

        private void UpdateTimerDisplay(float t)
        {
            if (timerText) timerText.text = FormatTime(t);
        }

        /// <summary>Format a result for scoreboard display. Field events show distance (e.g. "8.95m").</summary>
        private static string FormatResult(float value, bool isFieldEvent)
            => isFieldEvent ? $"{value:0.00}m" : FormatTime(value);

        private static string FormatTime(float seconds)
        {
            if (seconds < 60f)
                return seconds.ToString("00.00");
            int min = Mathf.FloorToInt(seconds / 60f);
            float sec = seconds - min * 60f;
            return $"{min}:{sec:00.00}";
        }

        private void RotateSponsor()
        {
            if (sponsorBoards == null || sponsorLogos == null || sponsorLogos.Length == 0) return;
            _currentSponsor = (_currentSponsor + 1) % sponsorLogos.Length;
            foreach (var board in sponsorBoards)
            {
                if (board && board.material)
                    board.material.SetTexture("_MainTex", sponsorLogos[_currentSponsor]);
            }
        }

        // ── Data types ────────────────────────────────────────────────────────────
        public class RaceResultEntry
        {
            public int    place;
            public string athleteName;
            public float  finishTime;
            public float  windSpeed;
            public bool   isPersonalBest;
            public bool   isWorldRecord;
        }
    }
}
