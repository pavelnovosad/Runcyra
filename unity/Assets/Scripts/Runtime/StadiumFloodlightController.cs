using System.Collections;
using System.Collections.Generic;
using UnityEngine;

namespace RunCyra.Stadium
{
    /// <summary>
    /// Dynamic floodlight system for the athletics stadium.
    ///
    /// Manages all stadium lights (from ProceduralStadiumBuilder or manually assigned)
    /// and drives dramatic lighting sequences for key race moments.
    ///
    /// Features:
    ///   – Day / Dusk / Night presets with smooth transitions
    ///   – Pre-race ramp-up: lights power on sequentially mast-by-mast
    ///   – Focus beam: all lights converge on finish line for record attempt
    ///   – Celebration strobe: disco-style rapid cycle post-finish
    ///   – World-record golden wash: warm colour sweep
    ///   – Adaptive intensity: dim in daytime, full power at night
    ///   – Individual mast control (for power-on animation)
    ///   – Colour temperature control per time-of-day
    /// </summary>
    public class StadiumFloodlightController : MonoBehaviour
    {
        public static StadiumFloodlightController Instance { get; private set; }

        public enum TimeOfDay { Day, Dusk, Night }
        public enum LightMode  { Normal, Focus, Strobe, WorldRecord, PowerOff }

        [Header("Time of Day")]
        public TimeOfDay currentTime = TimeOfDay.Day;

        [Header("Light References")]
        public Light[] floodlights;          // assigned or auto-found
        public Light   torchFlame;
        public Light   flashLight;

        [Header("Intensity Presets")]
        public float dayIntensity    = 8_000f;
        public float duskIntensity   = 50_000f;
        public float nightIntensity  = 90_000f;

        [Header("Colour Temperature")]
        public Color dayColor   = new Color(1.00f, 0.98f, 0.92f);
        public Color duskColor  = new Color(1.00f, 0.85f, 0.65f);
        public Color nightColor = new Color(0.92f, 0.96f, 1.00f);

        [Header("Strobe")]
        [Range(1,20)] public float strobeRate   = 8f;
        public Color  strobeColorA             = Color.white;
        public Color  strobeColorB             = new Color(0.00f, 0.82f, 0.98f, 1f);

        [Header("World Record")]
        public Color  wrColor                  = new Color(1.00f, 0.84f, 0.00f, 1f);
        public float  wrIntensityMult          = 1.4f;

        // ── Private ───────────────────────────────────────────────────────────────
        private LightMode   _mode             = LightMode.Normal;
        private Coroutine   _activeCoroutine;
        private float[]     _baseLightIntensity;
        private Color[]     _baseLightColor;

        void Awake()
        {
            if (Instance != null && Instance != this) { Destroy(gameObject); return; }
            Instance = this;

            if (floodlights == null || floodlights.Length == 0)
                AutoFindLights();

            CacheBaseValues();
            ApplyTimeOfDay(currentTime, immediate: true);
        }

        // ── Public API ────────────────────────────────────────────────────────────
        public void SetTimeOfDay(TimeOfDay tod, float transitionDur = 3f)
        {
            currentTime = tod;
            if (_activeCoroutine != null) StopCoroutine(_activeCoroutine);
            _activeCoroutine = StartCoroutine(TransitionTimeOfDay(tod, transitionDur));
        }

        public void SetMode(LightMode mode)
        {
            if (_activeCoroutine != null) StopCoroutine(_activeCoroutine);
            _mode = mode;
            switch (mode)
            {
                case LightMode.Normal:
                    ApplyTimeOfDay(currentTime, immediate: true);
                    break;
                case LightMode.Focus:
                    _activeCoroutine = StartCoroutine(FocusMode());
                    break;
                case LightMode.Strobe:
                    _activeCoroutine = StartCoroutine(StrobeMode());
                    break;
                case LightMode.WorldRecord:
                    _activeCoroutine = StartCoroutine(WorldRecordMode());
                    break;
                case LightMode.PowerOff:
                    SetAllIntensity(0f);
                    break;
            }
        }

        public void TriggerPowerOnSequence(float perMastDelay = 0.3f)
        {
            StartCoroutine(PowerOnSequence(perMastDelay));
        }

        public void SetIndividualMast(int index, bool on)
        {
            if (floodlights == null || index >= floodlights.Length) return;
            floodlights[index].intensity = on ? GetTargetIntensity(currentTime) : 0f;
        }

        // ── Coroutines ────────────────────────────────────────────────────────────
        private IEnumerator TransitionTimeOfDay(TimeOfDay tod, float dur)
        {
            float[] startIntensity = new float[floodlights.Length];
            Color[] startColor     = new Color[floodlights.Length];
            for (int i = 0; i < floodlights.Length; i++)
            {
                startIntensity[i] = floodlights[i].intensity;
                startColor[i]     = floodlights[i].color;
            }
            float targetI = GetTargetIntensity(tod);
            Color targetC = GetTargetColor(tod);

            float t = 0f;
            while (t < dur)
            {
                t += Time.deltaTime;
                float a = t / dur;
                for (int i = 0; i < floodlights.Length; i++)
                {
                    if (floodlights[i] == null) continue;
                    floodlights[i].intensity = Mathf.Lerp(startIntensity[i], targetI, a);
                    floodlights[i].color     = Color.Lerp(startColor[i],     targetC, a);
                }
                if (torchFlame) torchFlame.intensity = Mathf.Lerp(
                    torchFlame.intensity, tod == TimeOfDay.Night ? 3000f : 800f, a);
                yield return null;
            }
        }

        private IEnumerator FocusMode()
        {
            // All lights dim except finish-line zone (every other mast brightens)
            float baseI = GetTargetIntensity(currentTime);
            for (int i = 0; i < floodlights.Length; i++)
            {
                if (floodlights[i] == null) continue;
                bool isFinishSide = (i % 2 == 0);
                float target = isFinishSide ? baseI * 1.3f : baseI * 0.4f;
                floodlights[i].intensity = target;
                floodlights[i].color     = isFinishSide
                    ? Color.Lerp(GetTargetColor(currentTime), Color.white, 0.3f)
                    : GetTargetColor(currentTime) * 0.8f;
            }
            yield break;
        }

        private IEnumerator StrobeMode()
        {
            float interval = 1f / strobeRate;
            bool  toggle   = false;
            while (_mode == LightMode.Strobe)
            {
                Color c = toggle ? strobeColorA : strobeColorB;
                SetAllColor(c);
                toggle = !toggle;
                yield return new WaitForSeconds(interval);
            }
        }

        private IEnumerator WorldRecordMode()
        {
            float dur   = 5f;
            float baseI = GetTargetIntensity(currentTime);
            float t     = 0f;
            while (t < dur)
            {
                t += Time.deltaTime;
                float pulse = Mathf.Sin(t * 4f) * 0.2f + 1f;
                SetAllIntensity(baseI * wrIntensityMult * pulse);
                SetAllColor(Color.Lerp(wrColor, GetTargetColor(currentTime), Mathf.Sin(t * 2f) * 0.5f + 0.5f));
                yield return null;
            }
            // Fade back
            yield return StartCoroutine(TransitionTimeOfDay(currentTime, 2f));
            _mode = LightMode.Normal;
        }

        private IEnumerator PowerOnSequence(float delay)
        {
            SetAllIntensity(0f);
            yield return new WaitForSeconds(0.5f);
            float target = GetTargetIntensity(currentTime);
            for (int i = 0; i < floodlights.Length; i++)
            {
                if (floodlights[i] == null) continue;
                StartCoroutine(RampLight(floodlights[i], 0f, target, 0.8f));
                yield return new WaitForSeconds(delay);
            }
        }

        private IEnumerator RampLight(Light l, float from, float to, float dur)
        {
            float t = 0f;
            while (t < dur)
            {
                t += Time.deltaTime;
                l.intensity = Mathf.Lerp(from, to, t / dur);
                yield return null;
            }
            l.intensity = to;
        }

        // ── Helpers ───────────────────────────────────────────────────────────────
        private void ApplyTimeOfDay(TimeOfDay tod, bool immediate)
        {
            float i = GetTargetIntensity(tod);
            Color c = GetTargetColor(tod);
            if (immediate)
            {
                SetAllIntensity(i);
                SetAllColor(c);
            }
        }

        private float GetTargetIntensity(TimeOfDay tod) => tod switch
        {
            TimeOfDay.Day  => dayIntensity,
            TimeOfDay.Dusk => duskIntensity,
            TimeOfDay.Night=> nightIntensity,
            _              => dayIntensity,
        };

        private Color GetTargetColor(TimeOfDay tod) => tod switch
        {
            TimeOfDay.Day  => dayColor,
            TimeOfDay.Dusk => duskColor,
            TimeOfDay.Night=> nightColor,
            _              => dayColor,
        };

        private void SetAllIntensity(float intensity)
        {
            if (floodlights == null) return;
            foreach (var l in floodlights) if (l) l.intensity = intensity;
        }

        private void SetAllColor(Color color)
        {
            if (floodlights == null) return;
            foreach (var l in floodlights) if (l) l.color = color;
        }

        private void CacheBaseValues()
        {
            if (floodlights == null) return;
            _baseLightIntensity = new float[floodlights.Length];
            _baseLightColor     = new Color[floodlights.Length];
            for (int i = 0; i < floodlights.Length; i++)
            {
                if (floodlights[i] == null) continue;
                _baseLightIntensity[i] = floodlights[i].intensity;
                _baseLightColor[i]     = floodlights[i].color;
            }
        }

        private void AutoFindLights()
        {
            var found = new List<Light>();
            foreach (var l in FindObjectsByType<Light>())
            {
                if (l.type == LightType.Spot && l.intensity > 10_000f)
                    found.Add(l);
            }
            floodlights = found.ToArray();
        }
    }
}
