using System.Collections.Generic;
using UnityEngine;
using TMPro;

public class StadiumWeatherAndTournamentRules : MonoBehaviour
{
    public enum WeatherCondition { ClearSunny, OvercastCalm, GustyWind, HeavyStadiumRain }

    [Header("Počasí na stadionu")]
    public WeatherCondition currentWeather = WeatherCondition.ClearSunny;
    [Range(0f, 1f)] public float rainIntensity = 0f;
    public ParticleSystem rainParticleSystem;
    public Renderer tartanTrackRenderer;

    [Header("Dynamický vítr a 3D Větrný rukáv (Windsock)")]
    public float baseWindSpeedMps = 1.2f;
    public float windGustAmplitudeMps = 1.4f;
    public Vector3 currentWindVector { get; set; }
    public Transform windsockTransform;

    [Header("Oficiální 60s časomíra na pokus (Shot Clock)")]
    public float attemptTimeLimitSec = 60f;
    public float remainingAttemptTimeSec { get; private set; }
    public bool isClockRunning = false;
    public TMP_Text shotClockDisplayText;

    private MaterialPropertyBlock _trackPropBlock;
    private static readonly int SmoothnessId = Shader.PropertyToID("_Smoothness");

    // Záznam skoku vysokého / skoku o tyči podle pravidel World Athletics
    public class VerticalJumpScorecard
    {
        public string athleteName;
        public float bestClearedHeightMeters = 0f;
        public int attemptsAtBestHeight = 0; // Rozhoduje při rovnosti výkonu (kritérium 1)
        public int totalMissesInCompetition = 0; // Rozhoduje při rovnosti výkonu (kritérium 2)
        public int consecutiveMisses = 0; // Při 3 nezdarech v řadě (XXX) skokan v soutěži končí!
        public bool isEliminated => consecutiveMisses >= 3;
    }

    private void Awake()
    {
        _trackPropBlock = new MaterialPropertyBlock();
        remainingAttemptTimeSec = attemptTimeLimitSec;
    }

    private void Update()
    {
        UpdateDynamicWindAndWindsock();
        UpdateRainAndWetTrackSurface();
        UpdateFieldEventShotClock();
    }

    public void UpdateDynamicWindAndWindsock()
    {
        // Plynulé poryvy větru pomocí Perlinova šumu
        float noise = (Mathf.PerlinNoise(Time.time * 0.25f, 0f) - 0.5f) * 2f;
        float windSpeed = baseWindSpeedMps + noise * windGustAmplitudeMps;

        float angleNoise = (Mathf.PerlinNoise(0f, Time.time * 0.15f) - 0.5f) * 35f;
        Vector3 windDir = Quaternion.Euler(0f, angleNoise, 0f) * Vector3.forward;

        currentWindVector = windDir * windSpeed;

        // Natočení 3D větrného rukávu na stadionu podle aktuálního směru a síly větru
        if (windsockTransform != null && currentWindVector.sqrMagnitude > 0.01f)
        {
            Quaternion targetRot = Quaternion.LookRotation(currentWindVector.normalized, Vector3.up);
            windsockTransform.rotation = Quaternion.Slerp(windsockTransform.rotation, targetRot, Time.deltaTime * 3f);
        }
    }

    public void UpdateRainAndWetTrackSurface()
    {
        if (rainParticleSystem != null)
        {
            var em = rainParticleSystem.emission;
            em.rateOverTime = rainIntensity * 1500f;
        }

        // Mokrý tartan odráží světla stadionu jako vodní hladina (Smoothness 0.65 -> 0.95)
        if (tartanTrackRenderer != null)
        {
            if (_trackPropBlock == null) _trackPropBlock = new MaterialPropertyBlock();
            tartanTrackRenderer.GetPropertyBlock(_trackPropBlock);
            _trackPropBlock.SetFloat(SmoothnessId, Mathf.Lerp(0.62f, 0.95f, rainIntensity));
            tartanTrackRenderer.SetPropertyBlock(_trackPropBlock);
        }
    }

    /// <summary>
    /// Spustí 60sekundový odpočet pro zahájení pokusu (skok daleký, tyč, výška, koule, disk, oštěp).
    /// </summary>
    public void StartAttemptShotClock(float seconds = 60f)
    {
        remainingAttemptTimeSec = seconds;
        isClockRunning = true;
    }

    public void UpdateFieldEventShotClock(float deltaTime = -1f)
    {
        if (!isClockRunning) return;

        float dt = deltaTime >= 0f ? deltaTime : Time.deltaTime;
        remainingAttemptTimeSec -= dt;
        if (shotClockDisplayText != null)
        {
            int secInt = Mathf.CeilToInt(Mathf.Max(0f, remainingAttemptTimeSec));
            shotClockDisplayText.text = secInt.ToString("00");
            // Posledních 15 sekund svítí hodiny varovně žlutě/červeně
            shotClockDisplayText.color = (secInt <= 15) ? Color.red : new Color(1f, 0.85f, 0.1f);
        }

        if (remainingAttemptTimeSec <= 0f)
        {
            isClockRunning = false;
            Debug.Log("[Referee] ČAS VYPRŠEL (60.0 s)! Pokus je vyhodnocen jako neplatný (X)!");
        }
    }

    /// <summary>
    /// Zaznamená pokus ve skoku vysokém / skoku o tyči podle oficiálních pravidel (O = překonal, X = shodil laťku).
    /// </summary>
    public void RecordVerticalJumpAttempt(VerticalJumpScorecard card, float barHeightMeters, bool clearedBar, int attemptNumberOnThisHeight)
    {
        if (card == null) return;
        isClockRunning = false;

        if (clearedBar)
        {
            card.bestClearedHeightMeters = Mathf.Max(card.bestClearedHeightMeters, barHeightMeters);
            card.attemptsAtBestHeight = attemptNumberOnThisHeight; // 1 = O, 2 = XO, 3 = XXO
            card.consecutiveMisses = 0; // Překonáním výšky se nuluje počítadlo křížků v řadě
        }
        else
        {
            card.consecutiveMisses++;
            card.totalMissesInCompetition++;
            if (card.isEliminated)
            {
                Debug.Log($"[Vertical Jump Judge] {card.athleteName} má 3 nezdary v řadě (XXX) a končí na výšce {card.bestClearedHeightMeters:F2} m.");
            }
        }
    }
}
