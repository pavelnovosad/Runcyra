using System.Collections;
using TMPro;
using UnityEngine;
using UnityEngine.UI;

/// <summary>
/// Race HUD controller with smooth animated fills, PB/WR flash overlays,
/// sprint intensity vignette, animated rank changes, and split-time flashes.
///
/// All value updates use lerp smoothing so the UI never jumps —
/// meters glide to their target and text flashes on significant events.
/// </summary>
public class RaceHudController : MonoBehaviour
{
    // ── UI References ──────────────────────────────────────────────────────────
    [Header("Text")]
    public TMP_Text eventText;
    public TMP_Text statusText;
    public TMP_Text metricsText;
    public TMP_Text splitsText;
    public TMP_Text timerText;
    public TMP_Text rankText;
    public TMP_Text splitFlashText;  // animated split time pop-in
    public TMP_Text pbDeltaText;     // +/- delta vs personal best

    [Header("Fills")]
    public Image progressFill;
    public Image speedFill;
    public Image fatigueFill;
    public Image rhythmFill;         // tap-rhythm quality bar

    [Header("Overlay Effects")]
    public Image vignetteImage;      // screen-edge sprint intensity
    public Image pbFlashImage;       // full-screen flash on PB pace
    public Image wrFlashImage;       // gold flash on WR pace
    public Image rankChangeBadge;    // rank change indicator badge
    public TMP_Text rankChangeDelta; // "+2" / "-1" rank change label

    [Header("Color Scheme")]
    public Color colorNormal    = new Color(0.85f, 0.85f, 0.85f, 1f);
    public Color colorGood      = new Color(0.30f, 0.90f, 0.55f, 1f);
    public Color colorDanger    = new Color(0.95f, 0.30f, 0.25f, 1f);
    public Color colorPB        = new Color(0.25f, 0.85f, 1.00f, 1f);
    public Color colorWR        = new Color(1.00f, 0.82f, 0.15f, 1f);
    public Color colorRhythmLow = new Color(0.95f, 0.45f, 0.10f, 1f);
    public Color colorRhythmHi  = new Color(0.25f, 0.90f, 0.35f, 1f);

    [Header("Smoothing")]
    [Range(1f, 20f)] public float fillSmoothSpeed   = 9f;
    [Range(1f, 20f)] public float colorSmoothSpeed  = 7f;
    [Range(1f, 20f)] public float vignetteSmoothSpeed = 5f;

    // ── Targets (set each frame, lerp applied in Update) ─────────────────────
    private float _targetProgress;
    private float _targetSpeed;
    private float _targetFatigue;
    private float _targetRhythm;
    private float _currentProgress;
    private float _currentSpeed;
    private float _currentFatigue;
    private float _currentRhythm;

    private Color _targetSpeedColor  = Color.white;
    private Color _targetFatigueColor= Color.white;
    private Color _targetRhythmColor = Color.white;
    private Color _currentSpeedColor = Color.white;
    private Color _currentFatigueColor = Color.white;
    private Color _currentRhythmColor  = Color.white;

    private float _vignetteTargetAlpha;
    private float _vignetteCurrentAlpha;

    private int   _lastRank = -1;
    private Coroutine _splitFlashRoutine;
    private Coroutine _rankChangeRoutine;
    private Coroutine _pbFlashRoutine;
    private Coroutine _wrFlashRoutine;

    // ── Bind (called by race controller to wire up references) ─────────────────
    public void Bind(
        TMP_Text eventText, TMP_Text statusText, TMP_Text metricsText,
        TMP_Text splitsText, TMP_Text timerText,
        Image progressFill, Image speedFill, Image fatigueFill)
    {
        this.eventText    = eventText;
        this.statusText   = statusText;
        this.metricsText  = metricsText;
        this.splitsText   = splitsText;
        this.timerText    = timerText;
        this.progressFill = progressFill;
        this.speedFill    = speedFill;
        this.fatigueFill  = fatigueFill;
    }

    // ── Snapshot apply ─────────────────────────────────────────────────────────
    public void ApplySnapshot(RaceHudSnapshot snapshot)
    {
        if (eventText   != null) eventText.text   = snapshot.EventLabel;
        if (statusText  != null) statusText.text  = snapshot.Status;
        if (metricsText != null) metricsText.text = snapshot.Metrics;
        if (splitsText  != null) splitsText.text  = snapshot.Splits;
        if (timerText   != null) timerText.text   = snapshot.Timer;

        _targetProgress = snapshot.Progress;
        _targetSpeed    = snapshot.SpeedFill;
        _targetFatigue  = snapshot.FatigueFill;
    }

    // ── Direct setters (callable from StadiumRaceController) ──────────────────
    public void SetEvent(string value)   { if (eventText   != null) eventText.text   = value; }
    public void SetStatus(string value)  { if (statusText  != null) statusText.text  = value; }
    public void SetMetrics(string value) { if (metricsText != null) metricsText.text = value; }
    public void SetSplits(string value)  { if (splitsText  != null) splitsText.text  = value; }
    public void SetTimer(string value)   { if (timerText   != null) timerText.text   = value; }

    public void SetProgress(float value) => _targetProgress = value;
    public void SetSpeed(float value)    => _targetSpeed    = value;

    // ── Field event HUD helpers ───────────────────────────────────────────────
    /// <summary>
    /// Displays a field event attempt result on the HUD.
    ///
    /// Updates metricsText with the distance (or FOUL), timerText with the
    /// attempt counter, and splitsText with the phase label (for Triple Jump).
    ///
    /// <paramref name="phaseLabel"/> — e.g. "HOP", "STEP", "JUMP", or empty for LJ.
    /// <paramref name="distance"/>   — jump distance in metres; ≤0 means foul.
    /// <paramref name="attempt"/>    — 1-based attempt number.
    /// <paramref name="maxAttempts"/>— total allowed attempts (e.g. 6).
    /// <paramref name="isFoul"/>     — overrides distance display with "FOUL".
    /// </summary>
    public void ShowFieldEventAttempt(string phaseLabel, float distance,
        int attempt, int maxAttempts, bool isFoul)
    {
        // Distance or foul label
        string distLabel = isFoul || distance <= 0f
            ? RunCyra.Core.L.Get("race.field.foul")
            : RunCyra.Core.L.Format("race.field.distance", $"{distance:0.00}");

        if (metricsText != null)
        {
            metricsText.text  = distLabel;
            metricsText.color = isFoul ? colorDanger : colorPB;
        }

        // Attempt counter
        if (timerText != null)
            timerText.text = RunCyra.Core.L.Format("race.field.attempt", attempt, maxAttempts);

        // Phase indicator (Triple Jump only — "HOP", "STEP", "JUMP" etc.)
        if (splitsText != null)
        {
            if (string.IsNullOrEmpty(phaseLabel))
                splitsText.text = string.Empty;
            else
            {
                string locKey = $"race.field.{phaseLabel.ToLowerInvariant()}";
                splitsText.text = RunCyra.Core.L.Get(locKey);   // returns key if not found
            }
        }

        // Valid flash on the PB overlay (reused for "VALID" confirmation — brief pulse)
        if (!isFoul && distance > 0f && pbFlashImage != null)
        {
            if (_pbFlashRoutine != null) StopCoroutine(_pbFlashRoutine);
            _pbFlashRoutine = StartCoroutine(PulseOverlay(pbFlashImage, colorGood, 0.22f, 0.35f));
        }
    }

    /// <summary>
    /// Updates the timer area with the current best distance for this session.
    /// Call after each valid attempt to keep the "session best" always visible.
    /// </summary>
    public void SetFieldSessionBest(float bestDistance, bool isSeasonBest)
    {
        if (bestDistance <= 0f) return;
        string label = isSeasonBest
            ? $"{RunCyra.Core.L.Get("race.field.season_best")} {bestDistance:0.00}m"
            : $"BEST  {bestDistance:0.00}m";
        if (statusText != null)
        {
            statusText.text  = label;
            statusText.color = isSeasonBest ? colorWR : colorGood;
        }
    }
    public void SetFatigue(float value)  => _targetFatigue  = value;

    // ── Rhythm quality bar ─────────────────────────────────────────────────────
    public void SetRhythm(float quality01)
    {
        _targetRhythm      = quality01;
        _targetRhythmColor = Color.Lerp(colorRhythmLow, colorRhythmHi, quality01);
    }

    // ── Rank display + animated badge ─────────────────────────────────────────
    public void SetRank(int place, int totalRunners)
    {
        if (rankText != null)
            rankText.text = $"{OrdinalSuffix(place)}/{totalRunners}";

        if (_lastRank > 0 && place != _lastRank)
        {
            int delta = _lastRank - place;  // positive = moved up
            ShowRankChange(delta);
        }
        _lastRank = place;
    }

    private void ShowRankChange(int delta)
    {
        if (rankChangeBadge == null || rankChangeDelta == null) return;
        if (_rankChangeRoutine != null) StopCoroutine(_rankChangeRoutine);
        _rankChangeRoutine = StartCoroutine(AnimateRankChange(delta));
    }

    private IEnumerator AnimateRankChange(int delta)
    {
        rankChangeDelta.text  = delta > 0 ? $"+{delta}" : delta.ToString();
        rankChangeDelta.color = delta > 0 ? colorGood : colorDanger;

        var badgeColor = rankChangeBadge.color;
        badgeColor.a   = 0f;
        rankChangeBadge.color = badgeColor;

        // Fade in
        float t = 0f;
        while (t < 0.25f)
        {
            t += Time.deltaTime;
            badgeColor.a = Mathf.Clamp01(t / 0.25f);
            rankChangeBadge.color = badgeColor;
            yield return null;
        }

        // Hold
        yield return new WaitForSeconds(1.2f);

        // Fade out
        t = 0f;
        while (t < 0.4f)
        {
            t += Time.deltaTime;
            badgeColor.a = 1f - Mathf.Clamp01(t / 0.4f);
            rankChangeBadge.color = badgeColor;
            yield return null;
        }
        badgeColor.a = 0f;
        rankChangeBadge.color = badgeColor;
    }

    // ── Split time flash ───────────────────────────────────────────────────────
    public void FlashSplitTime(string splitLabel, bool isFastest)
    {
        if (splitFlashText == null) return;
        if (_splitFlashRoutine != null) StopCoroutine(_splitFlashRoutine);
        _splitFlashRoutine = StartCoroutine(AnimateSplitFlash(splitLabel, isFastest));
    }

    private IEnumerator AnimateSplitFlash(string label, bool isFastest)
    {
        splitFlashText.text  = label;
        splitFlashText.color = isFastest ? colorGood : colorNormal;

        var rt = splitFlashText.rectTransform;
        Vector3 baseScale = Vector3.one;
        rt.localScale = baseScale * 0.6f;

        float t = 0f;
        while (t < 0.2f)
        {
            t += Time.deltaTime;
            float ease = 1f - Mathf.Pow(1f - t / 0.2f, 3f);
            rt.localScale = Vector3.Lerp(baseScale * 0.6f, baseScale * 1.15f, ease);
            yield return null;
        }
        t = 0f;
        while (t < 0.08f)
        {
            t += Time.deltaTime;
            rt.localScale = Vector3.Lerp(baseScale * 1.15f, baseScale, t / 0.08f);
            yield return null;
        }
        rt.localScale = baseScale;

        yield return new WaitForSeconds(1.6f);

        // Fade out
        var col = splitFlashText.color;
        t = 0f;
        while (t < 0.35f)
        {
            t += Time.deltaTime;
            col.a = 1f - t / 0.35f;
            splitFlashText.color = col;
            yield return null;
        }
        col.a = 0f;
        splitFlashText.color = col;
    }

    // ── PB / WR pace glow ──────────────────────────────────────────────────────
    public void TriggerPBPaceFlash()
    {
        if (_pbFlashRoutine != null) StopCoroutine(_pbFlashRoutine);
        _pbFlashRoutine = StartCoroutine(PulseOverlay(pbFlashImage, colorPB, 0.28f, 0.6f));
    }

    public void TriggerWRPaceFlash()
    {
        if (_wrFlashRoutine != null) StopCoroutine(_wrFlashRoutine);
        _wrFlashRoutine = StartCoroutine(PulseOverlay(wrFlashImage, colorWR, 0.38f, 0.9f));
    }

    private IEnumerator PulseOverlay(Image img, Color col, float peakAlpha, float duration)
    {
        if (img == null) yield break;
        col.a = 0f;
        img.color = col;

        float half = duration * 0.35f;
        float t = 0f;
        while (t < half)
        {
            t += Time.deltaTime;
            col.a = Mathf.SmoothStep(0f, peakAlpha, t / half);
            img.color = col;
            yield return null;
        }
        t = 0f;
        while (t < duration - half)
        {
            t += Time.deltaTime;
            col.a = Mathf.SmoothStep(peakAlpha, 0f, t / (duration - half));
            img.color = col;
            yield return null;
        }
        col.a = 0f;
        img.color = col;
    }

    // ── PB delta text (+0.12 / -0.08 vs PB) ──────────────────────────────────
    /// <summary>
    /// Displays a PB delta label.
    /// <para>Track events (isFieldEvent=false): negative delta = faster = green (PB colour).</para>
    /// <para>Field events (isFieldEvent=true): positive delta = farther = green (PB colour).</para>
    /// </summary>
    public void SetPBDelta(float delta, bool isFieldEvent = false)
    {
        if (pbDeltaText == null) return;
        if (Mathf.Abs(delta) < 0.001f) { pbDeltaText.text = ""; return; }
        string sign  = delta < 0 ? "-" : "+";
        string unit  = isFieldEvent ? "m" : "s";
        pbDeltaText.text  = $"{sign}{Mathf.Abs(delta):0.00}{unit}";
        // Improving: track needs delta ≤ 0 (faster); field needs delta ≥ 0 (farther).
        bool improving    = isFieldEvent ? delta >= 0f : delta <= 0f;
        pbDeltaText.color = improving ? colorPB : colorDanger;
    }

    // ── Vignette (sprint intensity) ────────────────────────────────────────────
    public void SetSprintIntensity(float intensity01)
    {
        _vignetteTargetAlpha = Mathf.Clamp01(intensity01) * 0.55f;
    }

    // ── Fatigue color coding ───────────────────────────────────────────────────
    public void SetFatigueWithColor(float fatigue01)
    {
        _targetFatigue      = fatigue01;
        _targetFatigueColor = fatigue01 > 0.75f ? colorDanger
                            : fatigue01 > 0.50f ? Color.Lerp(colorNormal, colorDanger, (fatigue01 - 0.5f) * 4f)
                            : colorNormal;
    }

    // ── Speed color coding ─────────────────────────────────────────────────────
    public void SetSpeedWithColor(float speed01)
    {
        _targetSpeed      = speed01;
        _targetSpeedColor = Color.Lerp(colorNormal, colorGood, speed01);
    }

    // ── Unity Update: smooth all lerps ────────────────────────────────────────
    private void Update()
    {
        float dt = Time.deltaTime;

        _currentProgress = Mathf.Lerp(_currentProgress, _targetProgress, dt * fillSmoothSpeed);
        _currentSpeed    = Mathf.Lerp(_currentSpeed,    _targetSpeed,    dt * fillSmoothSpeed);
        _currentFatigue  = Mathf.Lerp(_currentFatigue,  _targetFatigue,  dt * fillSmoothSpeed);
        _currentRhythm   = Mathf.Lerp(_currentRhythm,   _targetRhythm,   dt * fillSmoothSpeed);

        _currentSpeedColor   = Color.Lerp(_currentSpeedColor,   _targetSpeedColor,   dt * colorSmoothSpeed);
        _currentFatigueColor = Color.Lerp(_currentFatigueColor, _targetFatigueColor, dt * colorSmoothSpeed);
        _currentRhythmColor  = Color.Lerp(_currentRhythmColor,  _targetRhythmColor,  dt * colorSmoothSpeed);

        _vignetteCurrentAlpha = Mathf.Lerp(_vignetteCurrentAlpha, _vignetteTargetAlpha, dt * vignetteSmoothSpeed);

        ApplyFill(progressFill, _currentProgress, colorNormal);
        ApplyFill(speedFill,    _currentSpeed,    _currentSpeedColor);
        ApplyFill(fatigueFill,  _currentFatigue,  _currentFatigueColor);
        ApplyFill(rhythmFill,   _currentRhythm,   _currentRhythmColor);

        if (vignetteImage != null)
        {
            var vc = vignetteImage.color;
            vc.a = _vignetteCurrentAlpha;
            vignetteImage.color = vc;
        }
    }

    // ── Helpers ────────────────────────────────────────────────────────────────
    private static void ApplyFill(Image image, float value, Color tint)
    {
        if (image == null) return;
        var rect       = image.rectTransform;
        rect.anchorMin = Vector2.zero;
        rect.anchorMax = new Vector2(Mathf.Clamp01(value), 1f);
        rect.offsetMin = Vector2.zero;
        rect.offsetMax = Vector2.zero;
        image.color    = tint;
    }

    private static string OrdinalSuffix(int n) => (n % 100) switch
    {
        11 or 12 or 13 => $"{n}th",
        _ => (n % 10) switch { 1 => $"{n}st", 2 => $"{n}nd", 3 => $"{n}rd", _ => $"{n}th" }
    };
}
