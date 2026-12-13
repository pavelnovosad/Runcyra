using UnityEngine;
using UnityEngine.Audio;
using System.Collections.Generic;

/// <summary>
/// Race audio service with 3D spatialized competitor lane sounds,
/// wind noise modulation at high speed, directional competitor footsteps/breathing,
/// dynamic reverb based on stadium tier, and competitor-aware crowd reactivity.
/// </summary>
public sealed class RaceAudioService : MonoBehaviour
{
    // ── Channels ───────────────────────────────────────────────────────────────
    private AudioSource _sfx;
    private AudioSource _crowd;
    private AudioSource _ambience;
    private AudioSource _wind;
    private AudioSource _announcer;

    // ── Competitor spatial sources (one per lane) ──────────────────────────────
    private const int MAX_LANES = 8;
    private AudioSource[] _laneFootsteps;   // 3D positioned per lane
    private AudioSource[] _laneBreathing;   // 3D positioned per lane
    private float[]       _lanePositions;   // 0-1 race progress per lane
    private float[]       _nextLaneSoundTime;

    // ── Clips ──────────────────────────────────────────────────────────────────
    private AudioClip _crowdLoop;
    private AudioClip _rainLoop;
    private AudioClip _windLoop;
    private AudioClip _footstepClip;
    private AudioClip _breathClip;
    private AudioClip _uiClip;
    private AudioClip _crowdBurstClip;  // short crowd burst for overtake moments
    private readonly Dictionary<bool, AudioClip> _announcerCueClips = new();

    // ── State ──────────────────────────────────────────────────────────────────
    private float _nextFootstepTime;
    private float _nextBreathTime;
    private float _targetCrowdVolume = 0.18f;
    private float _windTargetVolume;
    private float _currentWindVolume;
    private float _stadiumReverb = 0.3f;   // 0-1: 0=outdoor track, 1=indoor velodrome
    private float _crowdBurstCooldown;

    // ── Track geometry (for lane spatialization) ──────────────────────────────
    private int       _playerLane = 4;   // 1-8

    // ── Initialize ─────────────────────────────────────────────────────────────
    public void Initialize(string weather, RaceAudioBank bank = null, int stadiumTier = 0, int playerLane = 4)
    {
        _playerLane = Mathf.Clamp(playerLane, 1, MAX_LANES);

        _sfx       ??= CreateSource("RaceSfx",       false, 0.62f, false);
        _crowd     ??= CreateSource("RaceCrowd",      true,  0.18f, false);
        _ambience  ??= CreateSource("RaceAmbience",   true,  0.16f, false);
        _wind      ??= CreateSource("RaceWind",       true,  0.00f, false);
        _announcer ??= CreateSource("RaceAnnouncer",  false, 0.44f, false);

        _crowd.Stop();
        _ambience.Stop();
        _wind.Stop();

        InitializeLaneSources();

        _crowdLoop    ??= bank?.crowdLoop    ?? MakeTone("CrowdLoop",  190f, 1.4f,  0.08f);
        _rainLoop     ??= bank?.rainLoop     ?? MakeTone("RainLoop",   720f, 1.2f,  0.05f);
        _windLoop     ??= bank?.windLoop     ?? MakeTone("WindLoop",   110f, 1.4f,  0.05f);
        _footstepClip ??= bank?.footstepClip ?? MakeTone("Footstep",    95f, 0.045f,0.28f);
        _breathClip   ??= bank?.breathClip   ?? MakeTone("Breath",     260f, 0.11f, 0.12f);
        _uiClip       ??= bank?.uiClip       ?? MakeTone("UiTick",     620f, 0.035f,0.18f);
        _crowdBurstClip ??= MakeTone("CrowdBurst", 220f, 0.18f, 0.45f);

        _crowd.clip = _crowdLoop;
        _crowd.Play();

        bool isRain = weather == "rain";
        _ambience.clip   = isRain ? _rainLoop : _windLoop;
        _ambience.volume = isRain ? 0.22f : 0.09f;
        _ambience.Play();

        _wind.clip = _windLoop;
        _wind.Play();

        // Stadium tier sets reverb and crowd scale
        _stadiumReverb = stadiumTier switch
        {
            0 => 0.05f,  // local: outdoor, small crowd
            1 => 0.12f,  // regional
            2 => 0.22f,  // national
            3 => 0.35f,  // continental
            4 => 0.55f,  // world
            5 => 0.70f,  // diamond league
            _ => 0.15f,
        };

        float tierCrowdBase = stadiumTier switch { 0 => 0.10f, 1 => 0.14f, 2 => 0.18f, 3 => 0.24f, 4 => 0.30f, 5 => 0.38f, _ => 0.18f };
        _targetCrowdVolume = tierCrowdBase;
        ConfigureStadiumReverb(stadiumTier);
    }

    // ── Lane spatialization ────────────────────────────────────────────────────
    private void InitializeLaneSources()
    {
        if (_laneFootsteps != null) return;

        _laneFootsteps     = new AudioSource[MAX_LANES];
        _laneBreathing     = new AudioSource[MAX_LANES];
        _lanePositions     = new float[MAX_LANES];
        _nextLaneSoundTime = new float[MAX_LANES];

        for (int i = 0; i < MAX_LANES; i++)
        {
            _laneFootsteps[i]  = CreateSource($"Lane{i+1}Footstep", false, 0.22f, true);
            _laneBreathing[i]  = CreateSource($"Lane{i+1}Breath",   false, 0.12f, true);

            // Position each lane source laterally (1.22m spacing)
            float laneX = (i - (_playerLane - 1)) * 1.22f;
            SetLanePosition(i, laneX, 0f);
        }
    }

    private void SetLanePosition(int laneIdx, float x, float z)
    {
        var pos = new Vector3(x, 0.8f, z);
        if (_laneFootsteps[laneIdx] != null)  _laneFootsteps[laneIdx].transform.position  = pos;
        if (_laneBreathing[laneIdx] != null)  _laneBreathing[laneIdx].transform.position  = pos;
    }

    // ── Per-frame: update lane audio positions and volumes ───────────────────
    private void Update()
    {
        float dt = Time.deltaTime;

        _crowd.volume        = Mathf.Lerp(_crowd.volume,  _targetCrowdVolume, dt * 1.8f);
        _currentWindVolume   = Mathf.Lerp(_currentWindVolume, _windTargetVolume, dt * 3f);
        _wind.volume         = _currentWindVolume;

        if (_crowdBurstCooldown > 0f)
            _crowdBurstCooldown -= dt;
    }

    // ── Player stride / breath ────────────────────────────────────────────────
    public void PlayStride(float elapsed, float speed, float rhythm)
    {
        if (_sfx == null || elapsed < _nextFootstepTime) return;
        var cadence       = Mathf.Lerp(0.19f, 0.09f, Mathf.Clamp01(speed / 11f));
        _nextFootstepTime = elapsed + cadence;
        _sfx.pitch        = Mathf.Lerp(0.88f, 1.18f, Mathf.Clamp01(rhythm));
        _sfx.PlayOneShot(_footstepClip, Mathf.Lerp(0.16f, 0.38f, Mathf.Clamp01(speed / 11f)));

        // Wind noise increases with speed (aerodynamic effect at 10+ m/s)
        _windTargetVolume = Mathf.Clamp01((speed - 8f) / 4f) * 0.28f;
    }

    public void PlayBreathing(float elapsed, float fatigue)
    {
        if (_sfx == null || elapsed < _nextBreathTime || fatigue < 0.28f) return;
        _nextBreathTime = elapsed + Mathf.Lerp(0.62f, 0.34f, fatigue);
        _sfx.pitch      = Mathf.Lerp(0.82f, 1.10f, fatigue);
        _sfx.PlayOneShot(_breathClip, Mathf.Lerp(0.08f, 0.24f, fatigue));
    }

    // ── Competitor spatial audio ──────────────────────────────────────────────
    /// <summary>
    /// Update competitor positions and trigger their spatial footsteps/breathing.
    /// Call each frame from StadiumRaceController with all runner positions.
    /// </summary>
    public void UpdateCompetitorAudio(float elapsed, int lane, float speed, float fatigue, float raceProgress)
    {
        int idx = Mathf.Clamp(lane - 1, 0, MAX_LANES - 1);
        if (idx == _playerLane - 1) return;  // skip player lane

        _lanePositions[idx] = raceProgress;

        // Z position: how far ahead/behind in track space (~0m = behind, +30m = far ahead)
        float relativeProgress = raceProgress - (_lanePositions[_playerLane - 1]);
        float relZ             = relativeProgress * 400f;  // scale to ~track length
        float laneX            = (idx - (_playerLane - 1)) * 1.22f;
        SetLanePosition(idx, laneX, relZ);

        // Volume fades with distance
        float dist   = Vector3.Distance(new Vector3(laneX, 0, relZ), Vector3.zero);
        float vol    = Mathf.Clamp01(1f - dist / 15f) * 0.22f;

        if (elapsed >= _nextLaneSoundTime[idx] && speed > 1f)
        {
            float cadence          = Mathf.Lerp(0.20f, 0.10f, Mathf.Clamp01(speed / 11f));
            _nextLaneSoundTime[idx]= elapsed + cadence;

            if (_footstepClip != null && _laneFootsteps[idx] != null)
            {
                _laneFootsteps[idx].pitch = Mathf.Lerp(0.85f, 1.12f, Mathf.Clamp01(speed / 11f));
                _laneFootsteps[idx].PlayOneShot(_footstepClip, vol);
            }

            if (fatigue > 0.35f && _breathClip != null && _laneBreathing[idx] != null)
            {
                _laneBreathing[idx].pitch = Mathf.Lerp(0.80f, 1.08f, fatigue);
                _laneBreathing[idx].PlayOneShot(_breathClip, vol * 0.55f);
            }
        }
    }

    // ── Crowd state ────────────────────────────────────────────────────────────
    public void SetCrowdState(float raceProgress, bool personalBestThreat, int place)
    {
        var finishRise   = Mathf.SmoothStep(0f, 1f, Mathf.InverseLerp(0.72f, 1f, raceProgress));
        var resultBoost  = personalBestThreat ? 0.20f : 0f;
        var placeBoost   = place <= 1 ? 0.12f : place <= 3 ? 0.06f : 0f;
        _targetCrowdVolume = Mathf.Clamp(0.14f + finishRise * 0.34f + resultBoost + placeBoost
                                         + _stadiumReverb * 0.12f, 0.08f, 0.82f);
    }

    /// <summary>Crowd burst when player overtakes a rival or is overtaken.</summary>
    public void TriggerOvertakeCrowdBurst(bool playerOvertook)
    {
        if (_crowdBurstCooldown > 0f) return;
        _crowdBurstCooldown = 2f;

        float vol = playerOvertook ? 0.55f : 0.35f;
        if (_crowd != null && _crowdBurstClip != null)
            _crowd.PlayOneShot(_crowdBurstClip, vol);

        _targetCrowdVolume = Mathf.Min(0.82f, _targetCrowdVolume + (playerOvertook ? 0.18f : 0.10f));
    }

    public void QuietForStart()                    => _targetCrowdVolume = 0.035f;

    public void CheerFinish(bool personalBest, int place)
    {
        _targetCrowdVolume = personalBest || place <= 1 ? 0.78f : place <= 3 ? 0.58f : 0.40f;
        _targetCrowdVolume += _stadiumReverb * 0.15f;
        _targetCrowdVolume  = Mathf.Min(0.98f, _targetCrowdVolume);
        PlayUiTick();
    }

    // ── Special cues ──────────────────────────────────────────────────────────
    public void AnnounceCue(string cue)
    {
        if (_announcer == null || string.IsNullOrEmpty(cue)) return;
        bool longCue = cue.Length > 12;
        if (!_announcerCueClips.TryGetValue(longCue, out var clip) || clip == null)
        {
            float frequency = longCue ? 440f : 520f;
            clip = MakeTone(longCue ? "AnnouncerCueLong" : "AnnouncerCueShort", frequency, 0.13f, 0.16f);
            _announcerCueClips[longCue] = clip;
        }
        _announcer.PlayOneShot(clip, 0.22f + _stadiumReverb * 0.08f);
    }

    private void OnDestroy()
    {
        foreach (var clip in _announcerCueClips.Values)
        {
            if (clip != null) Destroy(clip);
        }
        _announcerCueClips.Clear();
    }

    public void PlayUiTick()
    {
        if (_sfx != null && _uiClip != null)
            _sfx.PlayOneShot(_uiClip, 0.26f);
    }

    // ── Helpers ────────────────────────────────────────────────────────────────
    private AudioSource CreateSource(string sourceName, bool loop, float volume, bool spatial)
    {
        var go     = new GameObject(sourceName);
        go.transform.SetParent(transform, false);
        var source = go.AddComponent<AudioSource>();
        source.playOnAwake   = false;
        source.loop          = loop;
        source.volume        = volume;
        source.spatialBlend  = spatial ? 1f : 0f;
        source.rolloffMode   = spatial ? AudioRolloffMode.Linear : AudioRolloffMode.Logarithmic;
        source.minDistance   = spatial ? 0.5f : 1f;
        source.maxDistance   = spatial ? 20f  : 500f;
        return source;
    }

    // A tier previously changed only the volume multiplier.  The public address
    // character of a championship stadium is primarily its reflections, so apply
    // a restrained source filter to non-positional broadcast layers.
    private void ConfigureStadiumReverb(int stadiumTier)
    {
        var preset = GetStadiumReverbPreset(stadiumTier);

        ConfigureReverbFilter(_crowd, preset);
        ConfigureReverbFilter(_ambience, preset);
        ConfigureReverbFilter(_announcer, preset);
    }

    /// <summary>Maps venue scale to an audible but restrained broadcast-space treatment.</summary>
    public static AudioReverbPreset GetStadiumReverbPreset(int stadiumTier)
    {
        return stadiumTier switch
        {
            >= 4 => AudioReverbPreset.Arena,
            3 => AudioReverbPreset.Auditorium,
            2 => AudioReverbPreset.Concerthall,
            _ => AudioReverbPreset.Off,
        };
    }

    private static void ConfigureReverbFilter(AudioSource source, AudioReverbPreset preset)
    {
        if (source == null) return;
        var filter = source.GetComponent<AudioReverbFilter>();
        if (preset == AudioReverbPreset.Off)
        {
            if (filter != null) filter.enabled = false;
            return;
        }
        filter ??= source.gameObject.AddComponent<AudioReverbFilter>();
        filter.reverbPreset = preset;
        filter.enabled = true;
    }

    private static AudioClip MakeTone(string name, float freq, float duration, float amplitude)
        => RacePresentationService.CreateToneClip(name, freq, duration, amplitude);
}
