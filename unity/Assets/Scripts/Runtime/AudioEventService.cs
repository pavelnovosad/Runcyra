using System;
using System.Collections.Generic;
using UnityEngine;
using RunCyra;

/// <summary>
/// Structured audio event hooks for RunCyra.
/// Provides named event triggers and mixer routing for all game zones.
/// Covers items 901-1000 of the RunCyra upgrade plan.
/// </summary>
public sealed class AudioEventService : MonoBehaviour
{
    // -------------------------------------------------------------------------
    // AudioEventType constants
    // -------------------------------------------------------------------------

    public static class AudioEventType
    {
        // Race
        public const string StartPistol      = "Race.StartPistol";
        public const string CountdownBeep    = "Race.CountdownBeep";
        public const string FalseStart       = "Race.FalseStart";
        public const string RaceAmbience     = "Race.RaceAmbience";
        public const string FootstepStride   = "Race.FootstepStride";
        public const string BreathFatigue    = "Race.BreathFatigue";
        public const string CrowdHush        = "Race.CrowdHush";
        public const string CrowdRise        = "Race.CrowdRise";
        public const string CrowdCheer       = "Race.CrowdCheer";
        public const string FinishFlash      = "Race.FinishFlash";
        public const string SplitBeacon      = "Race.SplitBeacon";
        public const string LapBell          = "Race.LapBell";
        public const string ReplayStart      = "Race.ReplayStart";
        public const string CrampSpasm       = "Race.CrampSpasm";

        // UI
        public const string MenuSelect       = "UI.MenuSelect";
        public const string MenuBack         = "UI.MenuBack";
        public const string ZoneEnter        = "UI.ZoneEnter";
        public const string ZoneExit         = "UI.ZoneExit";
        public const string OverlayOpen      = "UI.OverlayOpen";
        public const string OverlayClose     = "UI.OverlayClose";
        public const string ButtonTap        = "UI.ButtonTap";
        public const string AchievementUnlock  = "UI.AchievementUnlock";
        public const string ChallengeComplete  = "UI.ChallengeComplete";
        public const string PBCelebration    = "UI.PBCelebration";
        public const string WinCelebration   = "UI.WinCelebration";

        // Campus
        public const string FountainLoop         = "Campus.FountainLoop";
        public const string FlagFlutter          = "Campus.FlagFlutter";
        public const string NPCChatter           = "Campus.NPCChatter";
        public const string StadiumApproach      = "Campus.StadiumApproach";
        public const string AmbientCrowdLoop     = "Campus.AmbientCrowdLoop";
        public const string DailyChallengeKiosk  = "Campus.DailyChallengeKiosk";

        // Field Events (Long Jump / Triple Jump)
        /// <summary>Rhythmic low thud: foot-strike pattern during the approach run.</summary>
        public const string FieldRunupFootsteps  = "Field.RunupFootsteps";
        /// <summary>Sharp impact snap at the takeoff board — the hardest foot plant.</summary>
        public const string FieldBoardHit        = "Field.BoardHit";
        /// <summary>Soft whoosh of air during the hang / flight phase.</summary>
        public const string FieldFlightWhoosh    = "Field.FlightWhoosh";
        /// <summary>Deep sand-thump + spray as the athlete lands in the pit.</summary>
        public const string FieldSandLanding     = "Field.SandLanding";
        /// <summary>Short buzzer / klaxon for a foul (board crossed).</summary>
        public const string FieldFoulBuzzer      = "Field.FoulBuzzer";
        /// <summary>Rising fanfare sting played immediately after a PB mark.</summary>
        public const string FieldPBFanfare       = "Field.PBFanfare";
        /// <summary>Triumphant sustained sting for a world record.</summary>
        public const string FieldWRFanfare       = "Field.WRFanfare";
        /// <summary>Gentle measurement beep when the distance is being marked.</summary>
        public const string FieldMeasurementBeep = "Field.MeasurementBeep";
        /// <summary>Crisp celebratory tone on clearing the High Jump or Pole Vault bar.</summary>
        public const string FieldBarClearance    = "Field.BarClearance";
        /// <summary>Rattling clatter of an aluminium/fiberglass crossbar falling onto the mat/ground.</summary>
        public const string FieldBarDislodge     = "Field.BarDislodge";
        /// <summary>Sharp air-cutting whoosh at javelin release.</summary>
        public const string FieldJavelinRelease  = "Field.JavelinRelease";
        /// <summary>Solid impale thud when the javelin tip sticks into the turf.</summary>
        public const string FieldJavelinImpact   = "Field.JavelinImpact";
        /// <summary>Explosive heave grunt and release of the shot put.</summary>
        public const string FieldShotRelease     = "Field.ShotRelease";
        /// <summary>Deep heavy crater impact when the 16-pound shot hits the turf.</summary>
        public const string FieldShotImpact      = "Field.ShotImpact";
        /// <summary>Rhythmic crowd clap for field jumping runups.</summary>
        public const string FieldCrowdClap       = "Field.CrowdClap";

        // Weather
        public const string RainLoop    = "Weather.RainLoop";
        public const string WindLoop    = "Weather.WindLoop";
        public const string ColdBreeze  = "Weather.ColdBreeze";
        public const string HeatHaze    = "Weather.HeatHaze";

        // Venue
        public const string ShopAmbience       = "Venue.ShopAmbience";
        public const string MuseumAmbience     = "Venue.MuseumAmbience";
        public const string LabAmbience        = "Venue.LabAmbience";
        public const string RecoveryAmbience   = "Venue.RecoveryAmbience";
        public const string GymAmbience        = "Venue.GymAmbience";
        public const string CoachAmbience      = "Venue.CoachAmbience";
        public const string NutritionAmbience  = "Venue.NutritionAmbience";
        public const string TravelAmbience     = "Venue.TravelAmbience";
        public const string MediaAmbience      = "Venue.MediaAmbience";
    }

    // -------------------------------------------------------------------------
    // Private fields
    // -------------------------------------------------------------------------

    private AudioSource _sfx;
    private AudioSource _music;
    private AudioSource _ambient;
    private AudioSource _announcer;

    private int _qualityPreset;
    private string _weatherId;

    private readonly Dictionary<string, AudioClip> _clipCache = new Dictionary<string, AudioClip>(StringComparer.Ordinal);

    // -------------------------------------------------------------------------
    // Initialize
    // -------------------------------------------------------------------------

    /// <summary>
    /// Creates the four AudioSources and pre-generates all standard procedural clips.
    /// Call once after adding this component, before any Play calls.
    /// </summary>
    public void Initialize(int qualityPreset, string weatherId)
    {
        _qualityPreset = Mathf.Clamp(qualityPreset, 0, 2);
        _weatherId = weatherId ?? "clear";

        // SFX — one-shot effects, no loop
        _sfx = CreateSource("SFX", volume: 1.0f, loop: false, priority: 128);

        // Music — looping background, lower volume
        _music = CreateSource("Music", volume: 0.22f, loop: true, priority: 256);

        // Ambient — looping ambient layer
        _ambient = CreateSource("Ambient", volume: 0.18f, loop: true, priority: 200);

        // Announcer — voice / sting layer
        _announcer = CreateSource("Announcer", volume: 0.82f, loop: false, priority: 64);

        // Pre-generate all standard procedural clips
        RegisterTone(AudioEventType.StartPistol,      180f,  0.08f,  0.90f);
        RegisterTone(AudioEventType.CountdownBeep,    880f,  0.06f,  0.55f);
        RegisterTone(AudioEventType.FalseStart,       440f,  0.30f,  0.70f);
        RegisterTone(AudioEventType.FootstepStride,    95f,  0.045f, 0.30f);
        RegisterTone(AudioEventType.BreathFatigue,    260f,  0.11f,  0.13f);
        RegisterTone(AudioEventType.CrowdHush,        130f,  1.20f,  0.06f);
        RegisterTone(AudioEventType.CrowdRise,        195f,  1.50f,  0.22f);
        RegisterTone(AudioEventType.CrowdCheer,       220f,  0.80f,  0.35f);
        RegisterTone(AudioEventType.FinishFlash,      660f,  0.12f,  0.55f);
        RegisterTone(AudioEventType.SplitBeacon,      550f,  0.05f,  0.28f);
        RegisterTone(AudioEventType.LapBell,          740f,  0.18f,  0.48f);
        RegisterTone(AudioEventType.MenuSelect,       620f,  0.04f,  0.20f);
        RegisterTone(AudioEventType.AchievementUnlock, 880f, 0.25f,  0.38f);
        RegisterTone(AudioEventType.PBCelebration,   1100f,  0.40f,  0.45f);
        RegisterTone(AudioEventType.WinCelebration,   990f,  0.50f,  0.50f);
        RegisterTone(AudioEventType.ZoneEnter,        520f,  0.08f,  0.22f);
        RegisterTone(AudioEventType.ZoneExit,         480f,  0.06f,  0.18f);
        RegisterTone(AudioEventType.MenuBack,         540f,  0.04f,  0.16f);
        RegisterTone(AudioEventType.ButtonTap,        640f,  0.03f,  0.18f);
        RegisterTone(AudioEventType.OverlayOpen,      580f,  0.07f,  0.20f);
        RegisterTone(AudioEventType.OverlayClose,     500f,  0.06f,  0.18f);
        RegisterTone(AudioEventType.ChallengeComplete,1200f, 0.35f,  0.42f);
        RegisterTone(AudioEventType.ReplayStart,      440f,  0.15f,  0.30f);
        RegisterTone(AudioEventType.CrampSpasm,       140f,  0.40f,  0.65f);

        // Field event sounds — synthesised procedural fallbacks
        // Real assets (WAV/OGG) can override these via AudioBank at runtime.
        RegisterTone(AudioEventType.FieldRunupFootsteps,   85f,  0.06f, 0.45f);  // low thud cadence
        RegisterTone(AudioEventType.FieldBoardHit,        160f,  0.09f, 0.70f);  // sharp plank hit
        RegisterTone(AudioEventType.FieldFlightWhoosh,    220f,  0.55f, 0.08f);  // soft air rush
        RegisterTone(AudioEventType.FieldSandLanding,      60f,  0.18f, 0.55f);  // deep sand thump
        RegisterTone(AudioEventType.FieldFoulBuzzer,      340f,  0.35f, 0.65f);  // klaxon buzz
        RegisterTone(AudioEventType.FieldPBFanfare,       880f,  0.60f, 0.52f);  // celebratory sting
        RegisterTone(AudioEventType.FieldWRFanfare,      1100f,  1.20f, 0.60f);  // sustained WR sting
        RegisterTone(AudioEventType.FieldMeasurementBeep, 660f,  0.08f, 0.28f);  // quiet measure beep
        RegisterTone(AudioEventType.FieldBarClearance,    780f,  0.45f, 0.48f);  // clear bar bell/chord
        RegisterTone(AudioEventType.FieldBarDislodge,     145f,  0.28f, 0.55f);  // hollow clatter
        RegisterTone(AudioEventType.FieldJavelinRelease,  480f,  0.16f, 0.40f);  // aerodynamic whoosh
        RegisterTone(AudioEventType.FieldJavelinImpact,   110f,  0.14f, 0.60f);  // solid ground impale
        RegisterTone(AudioEventType.FieldShotRelease,     190f,  0.22f, 0.50f);  // explosive push
        RegisterTone(AudioEventType.FieldShotImpact,       50f,  0.25f, 0.65f);  // deep heavy thud
        RegisterTone(AudioEventType.FieldCrowdClap,       280f,  0.05f, 0.60f);  // crisp crowd clap pulse

        // Weather loops — synthesised fallback tones
        RegisterTone(AudioEventType.RainLoop,        4200f,  2.00f,  0.04f);
        RegisterTone(AudioEventType.WindLoop,          88f,  2.00f,  0.04f);
        RegisterTone(AudioEventType.ColdBreeze,       160f,  2.00f,  0.03f);
        RegisterTone(AudioEventType.HeatHaze,         220f,  2.00f,  0.02f);

        // Zone and campus ambience loops
        RegisterTone(AudioEventType.RaceAmbience,      190f,  2.00f,  0.07f);
        RegisterTone(AudioEventType.AmbientCrowdLoop,  195f,  2.00f,  0.08f);
        RegisterTone(AudioEventType.ShopAmbience,      320f,  2.00f,  0.04f);
        RegisterTone(AudioEventType.MuseumAmbience,    180f,  2.00f,  0.03f);
        RegisterTone(AudioEventType.LabAmbience,       440f,  2.00f,  0.03f);
        RegisterTone(AudioEventType.RecoveryAmbience,  260f,  2.00f,  0.03f);
        RegisterTone(AudioEventType.GymAmbience,       110f,  2.00f,  0.04f);
        RegisterTone(AudioEventType.CoachAmbience,     300f,  2.00f,  0.03f);
        RegisterTone(AudioEventType.NutritionAmbience, 350f,  2.00f,  0.03f);
        RegisterTone(AudioEventType.TravelAmbience,    240f,  2.00f,  0.03f);
        RegisterTone(AudioEventType.MediaAmbience,     400f,  2.00f,  0.04f);
        RegisterTone(AudioEventType.FountainLoop,      680f,  2.00f,  0.05f);
        RegisterTone(AudioEventType.DailyChallengeKiosk,700f, 0.10f,  0.20f);

        // Apply quality preset
        ApplyQualityVolumes();

        // Start weather loop if relevant
        SetWeatherLoop(_weatherId);
    }

    // -------------------------------------------------------------------------
    // One-shot playback
    // -------------------------------------------------------------------------

    /// <summary>
    /// Plays the cached clip for the given event type as a one-shot on the SFX source.
    /// Logs a warning if the event type is not in the clip cache.
    /// </summary>
    public void Play(string eventType)
    {
        if (!TryGetClip(eventType, out var clip))
        {
            GameLog.Warn($"[AudioEventService] Unknown event type: '{eventType}'. No clip registered.");
            return;
        }

        _sfx.PlayOneShot(clip);
    }

    /// <summary>
    /// Plays the cached clip with an explicit volume override.
    /// </summary>
    public void PlayWithVolume(string eventType, float volume)
    {
        if (!TryGetClip(eventType, out var clip))
        {
            GameLog.Warn($"[AudioEventService] Unknown event type: '{eventType}'. No clip registered.");
            return;
        }

        _sfx.PlayOneShot(clip, Mathf.Clamp01(volume));
    }

    // -------------------------------------------------------------------------
    // Looping ambient
    // -------------------------------------------------------------------------

    /// <summary>
    /// Starts the ambient source looping with the clip for the given event type.
    /// Pass volume >= 0 to override; negative uses the cached default (0.18).
    /// </summary>
    public void StartLoop(string eventType, float volume = -1f)
    {
        if (!TryGetClip(eventType, out var clip))
        {
            GameLog.Warn($"[AudioEventService] StartLoop — unknown event type: '{eventType}'.");
            return;
        }

        _ambient.clip = clip;
        _ambient.loop = true;
        if (volume >= 0f)
            _ambient.volume = Mathf.Clamp01(volume);
        if (!_ambient.isPlaying)
            _ambient.Play();
    }

    /// <summary>
    /// Stops the ambient loop source.
    /// </summary>
    public void StopLoop()
    {
        if (_ambient != null && _ambient.isPlaying)
            _ambient.Stop();
    }

    // -------------------------------------------------------------------------
    // Music
    // -------------------------------------------------------------------------

    /// <summary>
    /// Starts the music source looping with the clip for the given event type.
    /// </summary>
    public void StartMusicLoop(string eventType, float volume = 0.22f)
    {
        if (!TryGetClip(eventType, out var clip))
        {
            GameLog.Warn($"[AudioEventService] StartMusicLoop — unknown event type: '{eventType}'.");
            return;
        }

        _music.clip = clip;
        _music.loop = true;
        _music.volume = Mathf.Clamp01(volume);
        if (!_music.isPlaying)
            _music.Play();
    }

    /// <summary>
    /// Stops the music loop source.
    /// </summary>
    public void StopMusic()
    {
        if (_music != null && _music.isPlaying)
            _music.Stop();
    }

    // -------------------------------------------------------------------------
    // Field event helpers
    // -------------------------------------------------------------------------

    /// <summary>
    /// Plays the correct audio sequence for a completed field event attempt.
    ///
    /// Call from <c>StadiumRaceController.OnFieldAttemptCompleted</c> immediately
    /// after the distance has been evaluated.
    ///
    /// <param name="isFoul">True → foul buzzer; false → landing + optional PB/WR sting.</param>
    /// <param name="isPB">True → plays PBFanfare after the landing sound.</param>
    /// <param name="isWR">True → plays WRFanfare instead of PBFanfare.</param>
    /// </summary>
    public void PlayFieldAttemptResult(bool isFoul, bool isPB = false, bool isWR = false)
    {
        if (isFoul)
        {
            Play(AudioEventType.FieldFoulBuzzer);
            return;
        }

        Play(AudioEventType.FieldSandLanding);
        Play(AudioEventType.FieldMeasurementBeep);

        if (isWR)       PlayWithVolume(AudioEventType.FieldWRFanfare, 0.70f);
        else if (isPB)  PlayWithVolume(AudioEventType.FieldPBFanfare, 0.58f);
    }

    /// <summary>
    /// Plays the board hit sound.  Call at the exact moment the athlete's foot
    /// strikes the takeoff board (before the flight phase).
    /// </summary>
    public void PlayFieldBoardHit() => Play(AudioEventType.FieldBoardHit);
    public void PlayFieldBarClearance() => Play(AudioEventType.FieldBarClearance);
    public void PlayFieldBarDislodge() => Play(AudioEventType.FieldBarDislodge);
    public void PlayFieldJavelinRelease() => Play(AudioEventType.FieldJavelinRelease);
    public void PlayFieldJavelinImpact() => Play(AudioEventType.FieldJavelinImpact);
    public void PlayFieldShotRelease() => Play(AudioEventType.FieldShotRelease);
    public void PlayFieldShotImpact() => Play(AudioEventType.FieldShotImpact);
    /// <summary>Plays a rhythmic crowd clapping pulse.</summary>
    public void PlayFieldCrowdClap(float volume = 0.75f) => PlayWithVolume(AudioEventType.FieldCrowdClap, volume);

    /// <summary>
    /// Starts a looped approach-run footstep rhythm.
    /// Stop it with <see cref="StopLoop"/> when the athlete leaves the ground.
    /// </summary>
    public void StartFieldRunupLoop(float volume = 0.40f)
        => StartLoop(AudioEventType.FieldRunupFootsteps, volume);

    // -------------------------------------------------------------------------
    // Crowd state
    // -------------------------------------------------------------------------

    /// <summary>
    /// Drives ambient crowd volume reactively based on race progress, PB threat, and win state.
    /// </summary>
    public void SetCrowdState(float raceProgress01, bool pbThreat, bool isWin)
    {
        if (_ambient == null) return;

        var progress = Mathf.Clamp01(raceProgress01);
        float targetVolume;

        if (progress < 0.70f)
        {
            // Quiet phase — crowd is hushed, watching
            targetVolume = 0.14f;
        }
        else if (progress >= 0.85f)
        {
            // Build toward finish — crowd rises
            targetVolume = 0.40f
                + (pbThreat ? 0.15f : 0f)
                + (isWin    ? 0.10f : 0f);
        }
        else
        {
            // Transition zone 0.70–0.85: linear ramp
            var t = (progress - 0.70f) / 0.15f;
            var high = 0.40f + (pbThreat ? 0.15f : 0f) + (isWin ? 0.10f : 0f);
            targetVolume = Mathf.Lerp(0.14f, high, t);
        }

        _ambient.volume = Mathf.Lerp(_ambient.volume, Mathf.Clamp01(targetVolume), Time.deltaTime * 2.5f);
    }

    // -------------------------------------------------------------------------
    // Announcer
    // -------------------------------------------------------------------------

    /// <summary>
    /// Plays the clip for the given event type on the announcer source (one-shot, voice/sting layer).
    /// </summary>
    public void PlayAnnouncer(string eventType)
    {
        if (!TryGetClip(eventType, out var clip))
        {
            GameLog.Warn($"[AudioEventService] PlayAnnouncer — unknown event type: '{eventType}'.");
            return;
        }

        _announcer.PlayOneShot(clip);
    }

    // -------------------------------------------------------------------------
    // Weather loop
    // -------------------------------------------------------------------------

    /// <summary>
    /// Starts the appropriate ambient weather loop or stops the loop for clear conditions.
    /// </summary>
    public void SetWeatherLoop(string weatherId)
    {
        _weatherId = weatherId ?? "clear";

        switch (_weatherId.ToLowerInvariant())
        {
            case "rain":
                StartLoop(AudioEventType.RainLoop, 0.22f);
                break;
            case "wind":
                StartLoop(AudioEventType.WindLoop, 0.09f);
                break;
            case "cold":
                StartLoop(AudioEventType.ColdBreeze, 0.06f);
                break;
            default:
                // clear or unrecognised — stop any weather loop
                StopLoop();
                break;
        }
    }

    // -------------------------------------------------------------------------
    // Zone ambient mapping
    // -------------------------------------------------------------------------

    /// <summary>
    /// Returns the AudioEventType constant appropriate for the given zone id.
    /// </summary>
    public string GetZoneAmbientEvent(string zoneId)
    {
        if (string.IsNullOrEmpty(zoneId))
            return AudioEventType.RaceAmbience;

        return zoneId.ToLowerInvariant() switch
        {
            "stadium"  => AudioEventType.RaceAmbience,
            "shop"     => AudioEventType.ShopAmbience,
            "museum"   => AudioEventType.MuseumAmbience,
            "lab"      => AudioEventType.LabAmbience,
            "recovery" => AudioEventType.RecoveryAmbience,
            "gym"      => AudioEventType.GymAmbience,
            "coach"    => AudioEventType.CoachAmbience,
            "nutrition"=> AudioEventType.NutritionAmbience,
            "travel"   => AudioEventType.TravelAmbience,
            "media"    => AudioEventType.MediaAmbience,
            "campus"   => AudioEventType.AmbientCrowdLoop,
            _          => AudioEventType.RaceAmbience,
        };
    }

    // -------------------------------------------------------------------------
    // Quality preset
    // -------------------------------------------------------------------------

    /// <summary>
    /// Applies quality scaling: quality 0 halves all non-race source volumes.
    /// </summary>
    public void SetQualityPreset(int preset)
    {
        _qualityPreset = Mathf.Clamp(preset, 0, 2);
        ApplyQualityVolumes();
    }

    // -------------------------------------------------------------------------
    // Cleanup
    // -------------------------------------------------------------------------

    /// <summary>
    /// Stops all audio sources and clears the clip cache.
    /// </summary>
    public void Cleanup()
    {
        StopAllSources();
        _clipCache.Clear();
    }

    // -------------------------------------------------------------------------
    // Unity lifecycle
    // -------------------------------------------------------------------------

    private void OnDestroy()
    {
        StopAllSources();
    }

    // -------------------------------------------------------------------------
    // Private helpers
    // -------------------------------------------------------------------------

    private AudioSource CreateSource(string label, float volume, bool loop, int priority)
    {
        var src = gameObject.AddComponent<AudioSource>();
        src.name = $"AudioEventService_{label}";
        src.volume = Mathf.Clamp01(volume);
        src.loop = loop;
        src.priority = priority;
        src.playOnAwake = false;
        src.spatialBlend = 0f; // 2D
        return src;
    }

    private void RegisterTone(string eventType, float frequency, float duration, float volume)
    {
        var clip = RacePresentationService.CreateToneClip(eventType, frequency, duration, volume);
        _clipCache[eventType] = clip;
    }

    private bool TryGetClip(string eventType, out AudioClip clip)
    {
        if (eventType != null && _clipCache.TryGetValue(eventType, out clip))
            return true;
        clip = null;
        return false;
    }

    private void ApplyQualityVolumes()
    {
        if (_qualityPreset == 0)
        {
            // Low quality: halve music and ambient volumes but keep SFX/announcer
            if (_music     != null) _music.volume     = Mathf.Clamp01(_music.volume     * 0.5f);
            if (_ambient   != null) _ambient.volume   = Mathf.Clamp01(_ambient.volume   * 0.5f);
        }
        // balanced (1) and high (2) use full volumes already set during Initialize
    }

    private void StopAllSources()
    {
        if (_sfx      != null && _sfx.isPlaying)      _sfx.Stop();
        if (_music    != null && _music.isPlaying)    _music.Stop();
        if (_ambient  != null && _ambient.isPlaying)  _ambient.Stop();
        if (_announcer!= null && _announcer.isPlaying) _announcer.Stop();
    }
}
